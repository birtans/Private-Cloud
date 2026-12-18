# Coolify Terraform — self-hosted services with Infisical secrets

One Terraform execution provisions the whole setup on
[Coolify](https://coolify.io), with **all secret values sourced from
[Infisical](https://infisical.com)** and photos stored in
[Backblaze B2](https://www.backblaze.com/cloud-storage):

- **Coolify services** — Vaultwarden (Bitwarden-compatible password vault)
  and Ente (self-hosted photo backup) as compose-based `coolify_service`
  resources.
- **Infisical** — one project per service family (Ente, Bitwarden), created
  by Terraform. **All secrets are generated automatically on the first apply**
  (Ente key encryption/hash, JWT secret, database password, Vaultwarden admin
  token, the B2 key pair) and stored write-only. **Values you later set in the
  Infisical UI are preserved** — the stack never reverts them.
- **Backblaze B2** — the photos bucket and a bucket-scoped application key
  for Ente, created by Terraform.
- **Coolify ↔ Infisical integration** — services consume secrets as
  `{{vault.KEY}}` environment references that Coolify resolves from Infisical
  at deploy time. Secret values never live in Terraform state as literals.

Everything here is generic: no servers, domains, or credentials are baked in.

## 1. Install Terraform

Terraform **>= 1.11** is required (the stack uses write-only secret
arguments). Install it for your platform following the official instructions:
<https://developer.hashicorp.com/terraform/downloads>.

Verify:

```bash
terraform version
```

## 2. Install Coolify on your server

Coolify needs a Linux server with SSH access. Minimum requirements: 2 CPU
cores, 2 GB RAM, 10 GB disk. On a fresh Ubuntu/Debian server, run the
official install script as root (or after `sudo -i`):

```bash
curl -fsSL https://cdn.coollabs.io/coolify/install.sh | sudo bash
```

The installer prints the next steps when it finishes — follow them. For
requirements, supported operating systems, and troubleshooting, see the
official guide: <https://coolify.io/docs/start-with-self-hosted>.

Coolify **>= v4.6.0** is required for the secret-manager integration (the
stack was verified against 4.7.x).

## 3. Create accounts and credentials

### 3.1 Coolify — admin account and API token

1. Open your Coolify instance (the installer prints the URL, usually
   `http://<server-ip>:8000`) and create the admin account.
2. Set the instance domain in Coolify's general settings if you want a proper
   hostname instead of an IP.
3. Create an API token under **User Settings → API Tokens** with the **full
   permission set — read, write, and delete** (Coolify checks permissions per
   operation). It goes in `terraform.tfvars` as `coolify_token` (step 5).
4. Collect the UUIDs you need from the UI:
   - **Server UUID:** Servers → your server.
   - **Project UUID:** create a project (e.g. `Self-hosted apps`) and take
     its UUID from the URL.

> **Token caveats:** API tokens limited to specific projects, environments,
> or resources cannot use instance-level endpoints (for example integration
> tokens and S3 storage destinations) — those calls fail with 403. Permissions
> are also checked **per operation**: a token without `delete` creates
> integration tokens fine but fails to delete them (`terraform destroy` → 403
> "Missing required permissions: delete"). Give the token the full permission
> set and no resource restrictions.

### 3.2 Infisical — bootstrap machine identity

Infisical holds every secret value. Terraform needs one machine identity to
authenticate with — it cannot create the identity it authenticates with, so
this one is manual:

1. Create an account at <https://eu.infisical.com> (or self-host and set
   `infisical_host`).
2. Create a **machine identity** with Universal Auth enabled and
   org-level rights to create projects and manage secrets (org admin is the
   simple choice for the bootstrap).
3. Note the **Client ID** and **Client Secret**; they go in
   `terraform.tfvars` as `infisical_client_id` /
   `infisical_client_secret`. The projects, environments, and
   secrets themselves are created by Terraform — you don't need to pre-create
   anything.

### 3.3 Infisical — Coolify reader identities (generated)

Nothing to do here: the stack creates one reader identity **per project**
during the first apply (org role `no-access`, `viewer` on its own project
only) and wires each one's client id/secret into a Coolify integration
token. Coolify resolves `{{vault.KEY}}` references at deploy time through
them.

This requires **coolify provider >= 0.1.38** (the #1149 fix, shipped
2026-12-11) — see Caveats.

### 3.4 Backblaze B2 — account and root key

1. Create an account and note your account/region details.
2. Create a **root application key** with the capabilities bucket and key
   management need (`listBuckets`, `readBucketInfo`, `writeBucketInfo`,
   `listFiles`, `readFiles`, `writeFiles`, `deleteFiles`). They go in
   `terraform.tfvars` as `b2_key_id` / `b2_application_key`.
3. This root key is a long-lived provider credential — keep it safe, and
   never use the master key. The **bucket-scoped key Ente actually uses is
   created by Terraform** and stored in Infisical.

## 4. Point DNS at your server

Create DNS records (A/AAAA) for the Coolify instance domain and for each
service hostname you will use (`vault_domain`, `museum_domain`,
`photos_domain`, `locker_domain`). Coolify's Traefik proxy obtains TLS
certificates automatically once the hostnames resolve to the server.

## 5. Configure this repository

```bash
git clone https://github.com/birtans/Private-Cloud/ && cd Private-Cloud
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars` — it holds **everything**, including all
credentials:

- Coolify: endpoint, API token, server and project UUIDs.
- Infisical: host, org id, environment slug, and the bootstrap identity's
  client id/secret (the Coolify reader identities are generated by the
  stack).
- Backblaze B2: bucket name/region and the root application key pair.
- Domains and the non-secret Ente settings.

> **Ente sign-ups are disabled by default.** `ente_disable_registration`
> defaults to `true`, so new users cannot register. To enable user creation,
> set `ente_disable_registration = false` in `terraform.tfvars` and re-apply
> — the stack does not flip it on its own.

**`terraform.tfvars` is the one secret-bearing file.** It is git-ignored:
never commit it, never paste it into chats or issues, and on shared machines
tighten it (`chmod 600` on Linux/macOS; restrict the file's ACL on Windows).
There are no environment variables anywhere in this stack.

The *generated* application secrets (Ente key encryption/hash, JWT secret,
DB password, the B2 key for Ente, Vaultwarden admin token) are **not** in
this file — the stack creates them directly in Infisical.

## 6. Run Terraform

```bash
terraform init
terraform plan
terraform apply
```

The first run creates: both Infisical projects (+ `prod` environment and root
folder), the two per-project reader identities with their access grants, the
B2 bucket and its application key, all seven secrets, the two Coolify
integration tokens, both services, their environment variables, and starts
the services after their configuration is in place.

**Every run after that is safe:** generated values are stable in state and
write-only values are never diffed, so the stack never overwrites anything —
including values you changed in the Infisical UI. A secret deleted in the UI
is recreated with the same value on the next apply.

Changes to a service's Compose configuration, URLs, or environment variables
trigger its start action again. A no-op `terraform apply` does not redeploy
services. Coolify may continue deploying asynchronously after Terraform
finishes.

## What gets generated (and what stays yours)

| Infisical project | Keys generated by the stack |
| --- | --- |
| Ente | `POSTGRES_PASSWORD`, `ENTE_JWT_SECRET`, `ENTE_KEY_ENCRYPTION`, `ENTE_KEY_HASH`, `ENTE_S3_B2_EU_CEN_KEY`, `ENTE_S3_B2_EU_CEN_SECRET` |
| Bitwarden | `ADMIN_TOKEN` |

- Ente's key formats replicate Ente's official generator
  (`server/tools/gen-random-keys`): `ENTE_KEY_ENCRYPTION` = 32 random bytes
  standard base64, `ENTE_KEY_HASH` = 64 random bytes standard base64,
  `ENTE_JWT_SECRET` = 32 random bytes URL-safe base64.
- `POSTGRES_USER` is fixed (`ente`) — it is not a secret, and the database
  healthcheck expects a known user.
- The stack generates all seven secrets on the first apply. Values you
  overwrite in the Infisical UI afterwards are preserved — write-only values
  are never diffed, so the stack never reverts them. To use your own value:
  let the first apply run, then overwrite it in the UI.
- The B2 application key is stack-owned: rotate it only through this stack
  (rotating it in the B2 console leaves the copy in Infisical stale, because
  write-only values are not updated).

## How secrets are handled

The design goal: **the repo describes wiring, Infisical holds values.**

```
   Terraform  ──(generate once, write-only)──▶  Infisical  ◀──(resolve {{vault.KEY}} at deploy)──  Coolify
```

- Secrets are written through `infisical_secret.value_wo` (write-only,
  Terraform ≥ 1.11), so the Infisical resources keep no copy in state.
- Coolify env vars hold `{{vault.KEY}}` references, resolved at deploy time —
  the values never enter Terraform or Coolify as Terraform-managed literals.

### What still lands in state (provider limitations)

Verified against the providers used here on 2026-12-10:

- `random_bytes` / `random_password` results for generated values,
- `b2_application_key.application_key` (B2 provider: no write-only support),
- the two reader identities' client secrets (Infisical provider: no
  write-only),
- the two `coolify_integration_token` tokens (Coolify provider: no
  write-only).

Protect the state file accordingly; move it to an encrypted remote backend
when you set one up. Every application secret value is otherwise absent from
state.

### Coolify encrypts at rest — back up APP_KEY

Coolify encrypts environment values and integration secrets before storing
them in its database, using the `APP_KEY` in `/data/coolify/source/.env`. A
Coolify database backup does **not** include the environment file: save
`APP_KEY` separately in a password manager or another secure location.
Without the matching key, a restored database cannot decrypt anything.

## Repository layout

```
.
├── versions.tf              # Terraform >= 1.11 + provider constraints
├── providers.tf             # coolify / infisical / b2 / random wiring
├── variables.tf             # ids, domains, B2 + Ente settings (no secrets)
├── infisical.tf             # projects, environments, folders, access grants
├── secrets.tf               # always-generate + write-only storage
├── b2.tf                    # the Ente bucket (+ endpoint local)
├── coolify-integration.tf   # integration token + per-service sources
├── service-bitwarden.tf     # Vaultwarden compose + env wiring
├── service-ente.tf          # Ente compose + env wiring
├── outputs.tf
├── terraform.tfvars.example
└── .gitignore
```

Services are declared directly in the root rather than behind a wrapper
module. A module would be the tidier abstraction at ten services; at two it
adds indirection, and it also trips a provider bug (see Caveats).

## Providers

| Provider | Source | Why |
| --- | --- | --- |
| Coolify | `coolify-terraform/coolify` `~> 0.1` | Only provider with real service support: `urls`, service flags, per-variable env resources, secret-manager integration. |
| Infisical | `Infisical/infisical` `~> 0.20` | Official. Projects, identities, and write-only secrets. |
| Backblaze B2 | `Backblaze/b2` `~> 0.14` | Official. Buckets and application keys. |
| Random | `hashicorp/random` `~> 3.7` | Generates the missing secret values. |

## Caveats

1. **A provider bug blocks `urls` inside a module.** `coolify_service.urls`
   fails `terraform validate` with *"Received unknown value, however the
   target type cannot handle unknown values"* when the attribute is assigned
   from a module variable. It validates fine when set directly on the
   resource in the root. This is why there is no wrapper module here.
2. **`destination_uuid` cannot be recovered by import.** It is left null,
   which is correct for a single-destination server. Set it only if you add
   destinations later — a wrong value forces replacement.
3. **Log redaction is a per-service decision.** `redact_all_env_values_in_logs`
   is `false` on the Ente example because the stack handles photo data and the
   operators chose visible logs; weigh that trade-off per service — especially
   anywhere credentials or personal data flow through environment variables.
4. **Requires coolify provider >= 0.1.38** — the #1149 fix (client-id
   validation deferred from plan to apply time) shipped in 0.1.38
   (2026-12-11). On 0.1.37, `terraform validate` and the first `plan` fail
   on `coolify_integration_token` with "Missing secret-manager URL" /
   "Missing Infisical client id" — `validate` never resolves references,
   and unfixed providers reject unknowns at plan time. Verified clean
   against the released 0.1.38.
5. **Provider maturity.** `coolify-terraform/coolify` is at `0.1.x` with very
   frequent releases. Read the changelog before bumping.
6. **Compose escaping.** `$${VAR}` in the heredocs produces a literal `${VAR}`
   that Coolify substitutes from the service env vars at deploy time, while
   `${var.x}` interpolates through Terraform. Never hand-write `COOLIFY_*`
   variables or Traefik labels — Coolify injects those at deploy time.
7. **B2 bucket CORS is managed outside the provider.** Ente's web clients
   upload/download straight from the browser to B2, which requires CORS rules
   on the bucket — but `Backblaze/b2` cannot manage them. `b2.tf` works around
   it with an apply-time B2 API call (`terraform_data` + `local-exec`, token
   from the `http` data source). Rules re-apply only when the origin list or
   bucket changes; adjust them via `b2_cors_allowed_origins`.

## Verification performed

- `terraform init` (all four providers resolved and locked)
- `terraform fmt -recursive` — clean
- `terraform validate` — passes except the two known artifacts of caveat 4
  (confirmed clean with literal substitutions)
- Ente key generation matched against `ente/ente`
  `server/tools/gen-random-keys/main.go` (lengths + encodings)
- Coolify integration fields matched against Coolify's secret-manager docs
  (Infisical Cloud base URL `https://app.infisical.com`, client id/secret,
  `secrets` capability)
