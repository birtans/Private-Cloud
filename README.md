# Coolify Terraform — self-hosted services with Infisical secrets

Terraform configuration for running self-hosted services on
[Coolify](https://coolify.io), with **all secret values sourced from
[Infisical](https://infisical.com)** and an optional
[Backblaze B2](https://www.backblaze.com/cloud-storage) bucket.

This repository is a worked example. It declares two compose-based Coolify
services — **Vaultwarden** (a Bitwarden-compatible password vault) and
**Ente** (self-hosted photo backup) — wires their environment variables to
Infisical secrets, and can optionally manage a B2 bucket. Everything is
generic: no servers, domains, or credentials are baked in.

What you get:

- Services described as code (`coolify_service` resources with
  docker-compose blocks).
- One source of truth for secrets (Infisical); nothing secret is committed.
- A guard that fails `terraform plan` when a required secret key is missing,
  so a container never starts with an empty password.
- Optional Backblaze B2 bucket management.

## 1. Install Terraform

Terraform **>= 1.6** is required. Install it for your platform following the
official instructions: <https://developer.hashicorp.com/terraform/downloads>.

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
> the S3 storage destinations used for backups). If you plan to manage
> backup destinations or other instance-wide settings, use a token without
> resource restrictions.

### 3.2 Infisical — project and machine identity

Infisical holds every secret value this configuration reads.

1. Create an account at <https://app.infisical.com> (or self-host Infisical
   and set `infisical_host` accordingly).
2. Create a project for this stack and an environment (e.g. `prod`).
3. Create the secret keys listed in
   [Required secret keys](#required-secret-keys) below, in the folder that
   `infisical_folder_path` points at (default `/`).
4. Create a **Universal Auth machine identity** and give it read access to
   the project/environment. Terraform authenticates with its **Client ID**
   and **Client Secret**; export them as
   `INFISICAL_UNIVERSAL_AUTH_CLIENT_ID` /
   `INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET`. The client ID is not secret;
   the secret belongs in the environment, never in this repository.

### 3.3 Backblaze B2 — optional

Only needed if you set `manage_b2_bucket = true`, or if you want a B2 bucket
for a service to upload to (Ente in this example uses one for photos).

1. Create an account at <https://www.backblaze.com/> and a bucket.
2. Create an **application key** under the account's App Access Keys.
3. Export `B2_APPLICATION_KEY_ID` and `B2_APPLICATION_KEY`.

## 4. Point DNS at your server

Create DNS records (A/AAAA) for the Coolify instance domain and for each
service hostname you will use (`vault_domain`, `museum_domain`,
`photos_domain`, `locker_domain` in the example). Coolify's Traefik proxy
obtains TLS certificates automatically once the hostnames resolve to the
server.

## 5. Configure this repository

```bash
git clone https://github.com/birtans/Private-Cloud/ && cd Private-Cloud
cp terraform.tfvars.example terraform.tfvars
```

Edit `terraform.tfvars`: your Coolify endpoint, server and project UUIDs,
domains, and Infisical settings. `terraform.tfvars` is git-ignored — it holds
no secrets either way, but keep it that way.

Then export the credentials:

```bash
export COOLIFY_TOKEN="***"                        # read + write scope
export INFISICAL_UNIVERSAL_AUTH_CLIENT_ID="***"   # from Infisical
export INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET="***"
# Only if manage_b2_bucket = true:
export B2_APPLICATION_KEY_ID="..."
export B2_APPLICATION_KEY="***"
```

## 6. Run Terraform

```bash
terraform init
terraform plan
terraform apply
```

If some Infisical keys are not filled in yet, `terraform plan` fails with
the list of missing keys. Either add them to Infisical first, or set
`seed_missing_secrets = true` to stand the stack up with an obvious
`SET_ME_IN_INFISICAL` placeholder and fill values in afterwards — adding the
real value to Infisical takes precedence on the next run. The
`mocked_secret_keys` output lists which keys are still on placeholders.

## Required secret keys

Create exactly these keys in Infisical (names must match; values are yours):

| Service    | Keys                                                                                                                                                                                                                                     |
| ---------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------                 |
| Vaultwarden | `ADMIN_TOKEN` (Web UI → Admin → generation token)                                                                                                                                                                                        |
| Ente         | `POSTGRES_USER`, `POSTGRES_PASSWORD`, `ENTE_JWT_SECRET`, `ENTE_KEY_ENCRYPTION`, `ENTE_KEY_HASH`, `ENTE_INTERNAL_DISABLE_REGISTRATION`, and the `ENTE_S3_B2_EU_CEN_*` set (`_KEY`, `_SECRET`, `_ENDPOINT`, `_REGION`, `_BUCKET`) for the B2 bucket Ente uploads photos to. |

See the Ente documentation for how to generate the encryption key, key
hash, and JWT secret; the compose file only consumes them.

## How secrets are handled

The design goal is simple: **the repo describes wiring, Infisical holds values.**

```
   Infisical  ──(read at plan time)──▶  Terraform  ──(write)──▶  Coolify
   secret values                        HCL                    env vars
```

- `secrets.tf` reads one folder from Infisical and exposes it as `local.secrets`.
- Each service references keys by name, e.g. `local.secrets["ADMIN_TOKEN"]`.
- The compose strings only ever contain `${VAR}` references, never values.
- A `terraform_data` precondition fails the plan if any expected key is
  missing, so a container never starts with an empty password.
- Values are marked sensitive and flow into `coolify_environment_variable`,
  which the provider treats as sensitive too.

### Compose escaping

In the heredoc compose blocks, `$${VAR}` produces a literal `${VAR}` that
Coolify substitutes from the service's environment variables at deploy time,
while `${var.domain}` interpolates through Terraform. Coolify also injects
its own `COOLIFY_*` variables and Traefik labels at deploy time — never
hand-write those into a compose block.

## Repository layout

```
.
├── versions.tf              # Terraform + provider version constraints
├── providers.tf             # Coolify, Infisical, B2 provider wiring
├── variables.tf             # Inputs (ids, domains, bucket settings)
├── secrets.tf               # Infisical data source + required-key guard
├── service-bitwarden.tf     # coolify_service + env vars
├── service-ente.tf          # coolify_service + env vars
├── b2.tf                    # Optional B2 bucket (opt-in)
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
| Coolify | `coolify-terraform/coolify` `~> 0.1` | Only provider with real service support: `urls`, service flags, per-variable env resources. |
| Infisical | `Infisical/infisical` `~> 0.20` | Official. `infisical_secrets` data source. |
| Backblaze B2 | `Backblaze/b2` `~> 0.14` | Official. Manages buckets/key scopes, not object data. |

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
4. **B2 bucket is opt-in** (`manage_b2_bucket = false`). If the bucket already
   exists, leave the flag off; turning it on makes Terraform own it, including
   its lifecycle and deletion policy.
5. **Provider maturity.** `coolify-terraform/coolify` is at `0.1.x` with very
   frequent releases. Read the changelog before bumping.
