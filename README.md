# Coolify Terraform — self-hosted services with Infisical secrets

One Terraform execution provisions the whole setup on
[Coolify](https://coolify.io), with **all secret values sourced from
[Infisical](https://infisical.com)** and photos stored in
[Backblaze B2](https://www.backblaze.com/cloud-storage):

- **Coolify services** — Vaultwarden (Bitwarden-compatible password vault)
  and Ente (self-hosted photo backup) as compose-based `coolify_service`
  resources.
- **Infisical** — one project per service family (Ente, Bitwarden), created
  by Terraform. **Secrets missing from Infisical are generated automatically**
  (Ente key encryption/hash, JWT secret, database password, Vaultwarden admin
  token, the B2 key pair) and stored write-only. **Secrets you set yourself
  are never overwritten** — the stack only fills gaps.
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
3. Create an API token under **User Settings → API Tokens** with **read and
   write** scopes. Export it as `COOLIFY_TOKEN` (step 5).
4. Collect the UUIDs you need from the UI:
   - **Server UUID:** Servers → your server.
   - **Project UUID:** create a project (e.g. `Self-hosted apps`) and take
     its UUID from the URL.

> **Token scoping caveat:** API tokens limited to specific projects,
> environments, or resources cannot use instance-level endpoints (for example
> integration tokens and S3 storage destinations). Use a token without
> resource restrictions, or those calls fail with 403.

### 3.2 Infisical — bootstrap machine identity

Infisical holds every secret value. Terraform needs one machine identity to
authenticate with — it cannot create the identity it authenticates with, so
this one is manual:

1. Create an account at <https://eu.infisical.com> (or self-host and set
   `infisical_host`).
2. Create a **machine identity** with Universal Auth enabled and
   org-level rights to create projects and manage secrets (org admin is the
   simple choice for the bootstrap).
3. Note the **Client ID** and **Client Secret**; export them as
   `INFISICAL_UNIVERSAL_AUTH_CLIENT_ID` /
   `INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET`. The projects, environments, and
   secrets themselves are created by Terraform — you don't need to pre-create
   anything.

### 3.3 Infisical — Coolify reader identity

Coolify resolves `{{vault.KEY}}` references at deploy time using its own
identity. Create a second machine identity for it:

1. Org role **no-access** (project access is granted by Terraform afterwards
   with the `viewer` role — this identity can only read secrets).
2. Universal Auth enabled; generate a **client secret**.
3. Note the **identity ID**, **client ID**, and **client secret**. The first
   two go in `terraform.tfvars`; the secret is exported as
   `INFISICAL_COOLIFY_CLIENT_SECRET`.

This identity is manual on purpose: the Coolify provider validates the client
id at plan time, and a Terraform-created identity would still be unknown on
the first plan.

### 3.4 Backblaze B2 — account and root key

1. Create an account and note your account/region details.
2. Create a **root application key** with the capabilities bucket and key
   management need (`listBuckets`, `readBucketInfo`, `writeBucketInfo`,
   `listFiles`, `readFiles`, `writeFiles`, `deleteFiles`). Export it as
   `B2_APPLICATION_KEY_ID` / `B2_APPLICATION_KEY`.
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

Edit `terraform.tfvars`: your Coolify endpoint, server and project UUIDs,
Infisical org id and the two identity ids, domains, and the B2 bucket name.
`terraform.tfvars` is git-ignored — and holds no secret values either way.

Then export the credentials.

Environment variables live only for the current shell session — no plaintext
file is created, and nothing lands in git or Terraform state.

**Linux & macOS** — bash and zsh accept identical syntax (macOS ships zsh by
default; the commands below work in both):

```bash
export COOLIFY_TOKEN="***"
export INFISICAL_UNIVERSAL_AUTH_CLIENT_ID="***"      # bootstrap identity
export INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="***"
export INFISICAL_COOLIFY_CLIENT_SECRET="***"          # reader identity
export B2_APPLICATION_KEY_ID="..."                    # root B2 key
export B2_APPLICATION_KEY="***"
```

**Windows (PowerShell):**

```powershell
$env:COOLIFY_TOKEN="***"
$env:INFISICAL_UNIVERSAL_AUTH_CLIENT_ID="***"
$env:INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="***"
$env:INFISICAL_COOLIFY_CLIENT_SECRET="***"
$env:B2_APPLICATION_KEY_ID="..."
$env:B2_APPLICATION_KEY="***"
```

Notes:

- Run Terraform in the **same terminal window** where you exported the
  variables — exported values do not carry over to new windows.
- To persist the Windows variables across sessions (stored in your user
  profile — less private, your call):
  `[Environment]::SetEnvironmentVariable("COOLIFY_TOKEN", "***", "User")`.
  `cmd.exe` works too (`set COOLIFY_TOKEN=*** but PowerShell is
  recommended.
- Tip for bash/zsh: prefix each line with a space to keep it out of your
  shell history (`HISTCONTROL=ignorespace`), or inject the values at runtime
  with a secrets runner (e.g. `infisical run -- terraform apply`) so they
  never sit in a shell at all.

## 6. Run Terraform

```bash
terraform init
terraform plan    # the secrets_to_generate output lists what will be created
terraform apply
```

The first run creates: both Infisical projects (+ `prod` environment and root
folder), the B2 bucket and its application key, the missing secrets, the
access grant for the reader identity, the Coolify integration token, both
services, and their environment variables.

**Every run after that is safe.** Keys that exist in Infisical — whether you
created them or a previous run generated them — are skipped and never
overwritten. Rotation is deliberate: change a value in Infisical, or delete
the key and let the stack regenerate it.

## What gets generated (and what stays yours)

| Infisical project | Keys generated when missing |
| --- | --- |
| Ente | `POSTGRES_PASSWORD`, `ENTE_JWT_SECRET`, `ENTE_KEY_ENCRYPTION`, `ENTE_KEY_HASH`, `ENTE_S3_B2_EU_CEN_KEY`, `ENTE_S3_B2_EU_CEN_SECRET` |
| Bitwarden | `ADMIN_TOKEN` |

- Ente's key formats replicate Ente's official generator
  (`server/tools/gen-random-keys`): `ENTE_KEY_ENCRYPTION` = 32 random bytes
  standard base64, `ENTE_KEY_HASH` = 64 random bytes standard base64,
  `ENTE_JWT_SECRET` = 32 random bytes URL-safe base64.
- `POSTGRES_USER` is fixed (`ente`) — it is not a secret, and the compose
  healthcheck expects a known user.
- The B2 key pair is treated as a unit: if either half is missing, a new
  application key is created and the missing half written from it. If you add
  one half by hand, add the other too.

## How secrets are handled

The design goal: **the repo describes wiring, Infisical holds values.**

```
   Infisical  ──(generate-if-missing, write-only)──▶  Terraform
        ▲                                                   │
        │                                    Coolify resolves {{vault.KEY}}
        └──────────────  Coolify (deploy time)  ◀───────────┘ at deploy
```

- Secrets are written through `infisical_secret.value_wo` (write-only,
  Terraform ≥ 1.11), so the Infisical resources keep no copy in state.
- Coolify env vars hold `{{vault.KEY}}` references, resolved at deploy time —
  the values never enter Terraform or Coolify as Terraform-managed literals.

### What still lands in state (provider limitations)

Verified against the providers used here on 2026-12-10:

- `random_bytes` / `random_password` results for generated values,
- `b2_application_key.application_key` (B2 provider: no write-only support),
- the reader identity's client secret (Infisical provider: no write-only),
- `coolify_integration_token.token` (Coolify provider: no write-only).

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
├── secrets.tf               # generate-if-missing + write-only storage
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
4. **`terraform validate` shows two bogus errors** on
   `coolify_integration_token` ("Missing secret-manager URL" / "Missing
   Infisical client id"). `validate` does not load variable values, so the
   provider's plan-time check sees them as unknown. With real tfvars values
   `terraform plan` is unaffected — verified by substituting literals
   (validate passes clean).
5. **Provider maturity.** `coolify-terraform/coolify` is at `0.1.x` with very
   frequent releases. Read the changelog before bumping.
6. **Compose escaping.** `$${VAR}` in the heredocs produces a literal `${VAR}`
   that Coolify substitutes from the service env vars at deploy time, while
   `${var.x}` interpolates through Terraform. Never hand-write `COOLIFY_*`
   variables or Traefik labels — Coolify injects those at deploy time.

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
