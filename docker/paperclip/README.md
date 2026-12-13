# Paperclip

Self-hosted [Paperclip](https://paperclip.ing/) instance, an open-source platform for running teams of AI agents. It runs as one Docker container from the official image, stores its data in the shared PostgreSQL server ([`docker/postgres`](../postgres/README.md)), and is reached through Cloudflare Tunnel at:

**https://paperclip.vidsikmultipurpose.com.np**

Suggested location in this repository: `docker/paperclip/README.md`.

---

## Status

Last updated: 2026-12-13

| Item | Status | Notes |
|---|---|---|
| `paperclip` database and user in shared PostgreSQL | Verified | Listed by `\l` |
| Container start and database migrations | Verified | 512 migrations applied on first start, about 3 minutes on this hardware. Server listens on port 3100 |
| Public URL through Cloudflare Tunnel | Verified | The page loaded and showed the first-admin screen |
| First admin account | Verified | `/api/health` reports `bootstrapStatus: ready` |
| Free OpenCode model runs inside the container | Verified | `opencode/deepseek-v4.1-flash-free` answered a test prompt |
| Agent created in the Paperclip UI with the OpenCode adapter | **Pending** | See [Models and agents](#models-and-agents) |
| Open sign-up disabled (`PAPERCLIP_AUTH_DISABLE_SIGN_UP=true`) | **Pending** | Do this now that the admin exists |
| Cloudflare Access policy in front of the route | **Pending** | Recommended second layer |
| Automatic hourly database backups appear on disk | **Pending** | `/api/health` showed the warning "No recent database backup was found" shortly after first start |
| Backup, restore and upgrade commands in this file | **Not yet tested** | Test once before relying on them |

---

## 1. Architecture

| Component | Detail |
|---|---|
| Image | `ghcr.io/paperclipai/paperclip`, official image, pinned by digest in `docker-compose.yml` |
| Container | `paperclip`, runs as user `node` (UID 1000), listens on port `3100` inside Docker |
| Database | Shared PostgreSQL, database `paperclip`, user `paperclip`, host `postgres` on the `database` network |
| Public access | Cloudflare Tunnel route `paperclip.vidsikmultipurpose.com.np` to `http://paperclip:3100` over the `proxy` network |
| Host ports | None published |
| Mode | `authenticated` deployment mode, `public` exposure, explicit public URL |
| Data | `./data` mounted at `/paperclip` (secrets key, uploads, agent workspaces, automatic database backups) |

```text
                  Internet
                     |
            Cloudflare Tunnel
                     |
             network: proxy
                     |
                 paperclip  ------ network: database ------ PostgreSQL (shared)
                  :3100                                     postgres:5432
                     |
                ./data  ->  /paperclip
```

The container is on the `proxy` network, so it can reach other containers on that network (for example n8n). It cannot reach Media Tools, which is only on the n8n Compose default network.

---

## 2. Directory structure

### GitHub repository

```text
docker/paperclip/
├── README.md
├── docker-compose.yml
└── .env.example
```

### Server

```text
/home/rabikryadav/docker/paperclip/
├── docker-compose.yml
├── .env                 # real secrets, never committed
├── .env.example
├── data/                # persistent data, never committed
└── src/                 # optional clone of the Paperclip repository, used only to read its docs and CLI source, never committed
```

---

## 3. Prerequisites

- Docker Engine and Docker Compose.
- External Docker networks `proxy` and `database`.
- The shared PostgreSQL running and healthy ([`docker/postgres`](../postgres/README.md)).
- Cloudflare Tunnel (cloudflared) connected to the `proxy` network.
- A domain name managed in Cloudflare.
- Roughly 20 GB of free disk. Docker reported 17.4 GB of disk use for the image.
- At least 1 GiB of RAM available for the container. Observed use at idle was about 400 to 500 MiB.

```bash
docker network ls | grep -E 'proxy|database'
cd /home/rabikryadav/docker/postgres && docker compose ps
```

---

## 4. Configuration

### `docker-compose.yml`

The image digest below is the one that was installed on 2026-12-13 from the `latest` tag. Replace it when upgrading (see [Updating](#9-updating)).

```yaml
services:
  paperclip:
    image: ghcr.io/paperclipai/paperclip@sha256:587d4519df5ddeb56b1f23f69692211f959b6ce7ed64dab8c91e8bec89d114f2
    container_name: paperclip
    restart: unless-stopped
    pids_limit: 2048
    stop_grace_period: 90s
    environment:
      HOST: "0.0.0.0"
      PORT: "3100"
      SERVE_UI: "true"
      PAPERCLIP_HOME: "/paperclip"
      DATABASE_URL: "postgres://paperclip:${PAPERCLIP_DB_PASSWORD}@postgres:5432/paperclip"
      PAPERCLIP_DEPLOYMENT_MODE: "authenticated"
      PAPERCLIP_DEPLOYMENT_EXPOSURE: "public"
      PAPERCLIP_PUBLIC_URL: "${PAPERCLIP_PUBLIC_URL}"
      BETTER_AUTH_SECRET: "${BETTER_AUTH_SECRET:?BETTER_AUTH_SECRET must be set}"
      PAPERCLIP_TOOL_ACTION_SIGNING_SECRET: "${PAPERCLIP_TOOL_ACTION_SIGNING_SECRET:?must be set}"
      PAPERCLIP_AUTH_DISABLE_SIGN_UP: "${PAPERCLIP_AUTH_DISABLE_SIGN_UP:-false}"
      PAPERCLIP_AGENT_JWT_SECRET: "${PAPERCLIP_AGENT_JWT_SECRET:?must be set}"
      TRUST_PROXY: "1"
      ANTHROPIC_API_KEY: "${ANTHROPIC_API_KEY:-}"
      OPENAI_API_KEY: "${OPENAI_API_KEY:-}"
    volumes:
      - ./data:/paperclip
    networks: [proxy, database]
    mem_limit: 1g

networks:
  proxy:
    external: true
  database:
    external: true
```

### What the settings do

| Setting | Purpose |
|---|---|
| `DATABASE_URL` | Makes Paperclip use the shared PostgreSQL instead of its built-in database |
| `PAPERCLIP_DEPLOYMENT_MODE=authenticated` | Login is required |
| `PAPERCLIP_DEPLOYMENT_EXPOSURE=public` | Internet-facing deployment. Paperclip then requires an explicit public URL |
| `PAPERCLIP_PUBLIC_URL` | The address people use, `https://paperclip.vidsikmultipurpose.com.np`. Also used for login origins and invite links |
| `BETTER_AUTH_SECRET` | Signs login sessions |
| `PAPERCLIP_TOOL_ACTION_SIGNING_SECRET` | Separate secret for signed, approval-gated tool actions |
| `PAPERCLIP_AGENT_JWT_SECRET` | Signs the tokens agents use to call the Paperclip API. Without it the startup banner shows "Agent JWT missing" |
| `PAPERCLIP_AUTH_DISABLE_SIGN_UP` | Set to `true` after the first admin exists, so strangers cannot register |
| `TRUST_PROXY=1` | Paperclip trusts one proxy hop (Cloudflare Tunnel) for client addresses and HTTPS detection. Chosen from the documented `TRUST_PROXY` setting, not tested separately |
| `ANTHROPIC_API_KEY`, `OPENAI_API_KEY` | Optional. Empty by default. See [Models and agents](#models-and-agents) |
| `mem_limit: 1g` | Protects the other services on the 4 GB server. Raise it if agent runs need more |

### `.env.example`

```dotenv
PAPERCLIP_PUBLIC_URL=
BETTER_AUTH_SECRET=
PAPERCLIP_TOOL_ACTION_SIGNING_SECRET=
PAPERCLIP_DB_PASSWORD=
PAPERCLIP_AUTH_DISABLE_SIGN_UP=
ANTHROPIC_API_KEY=
OPENAI_API_KEY=
PAPERCLIP_AGENT_JWT_SECRET=
```

**Critical:** the three secrets (`BETTER_AUTH_SECRET`, `PAPERCLIP_TOOL_ACTION_SIGNING_SECRET`, `PAPERCLIP_AGENT_JWT_SECRET`) are generated once and never replaced. Replacing them breaks logins and signed actions. Keep a secure backup of the real `.env`.

---

## 5. Installation from scratch

Run on the server. The order below differs slightly from the live install, where the JWT secret was added after the first start. On a fresh install, add it from the start.

### 5.1 Create the database and user in the shared PostgreSQL

```bash
cd /home/rabikryadav/docker/postgres
echo "PAPERCLIP_DB_PASSWORD=$(openssl rand -hex 24)" >> .env
set -a; source .env; set +a
docker exec -i postgres psql -U pgadmin -d postgres -v ON_ERROR_STOP=1 -v p="$PAPERCLIP_DB_PASSWORD" <<'SQL'
CREATE ROLE paperclip LOGIN PASSWORD :'p';
CREATE DATABASE paperclip OWNER paperclip;
REVOKE ALL ON DATABASE paperclip FROM PUBLIC;
SQL
docker exec postgres psql -U pgadmin -d postgres -c '\l'
```

Expected: `CREATE ROLE`, `CREATE DATABASE`, `REVOKE`, and a database list that includes `paperclip`. Add `PAPERCLIP_DB_PASSWORD=` to `docker/postgres/.env.example`.

### 5.2 Create the project folder, `.env` and data directory

```bash
mkdir -p /home/rabikryadav/docker/paperclip
cd /home/rabikryadav/docker/paperclip
```

Create `docker-compose.yml` and `.env.example` with the contents shown above, then:

```bash
cat > .env <<EOF
PAPERCLIP_PUBLIC_URL=https://paperclip.vidsikmultipurpose.com.np
BETTER_AUTH_SECRET=$(openssl rand -hex 32)
PAPERCLIP_TOOL_ACTION_SIGNING_SECRET=$(openssl rand -hex 32)
PAPERCLIP_AGENT_JWT_SECRET=$(openssl rand -hex 32)
EOF
grep '^PAPERCLIP_DB_PASSWORD=' ../postgres/.env >> .env
chmod 600 .env

mkdir -p data
chown -R 1000:1000 data
```

The container runs as UID 1000, so `data/` must be owned by that user.

### 5.3 Pull the official image and pin it

The `sha-<commit>` image tags do not exist for every commit (a lookup of the cloned repository's commit returned "manifest unknown"). Use the published tags instead: `latest` (stable), `beta`, `nightly`, `canary`.

```bash
docker pull ghcr.io/paperclipai/paperclip:latest
DIGEST=$(docker inspect --format '{{index .RepoDigests 0}}' ghcr.io/paperclipai/paperclip:latest)
echo "$DIGEST"
```

Put that value on the `image:` line of `docker-compose.yml`, then validate:

```bash
docker compose config -q && echo "config OK"
```

Use `-q`, because plain `docker compose config` prints secret values.

### 5.4 Start

```bash
docker compose up -d
sleep 40
docker compose ps
docker compose logs --tail 40 paperclip
```

On the first start Paperclip applies its database migrations. This took about 3 minutes here. **Do not stop or restart the container while migrations are running.** The startup banner should show:

- `Mode external-postgres`
- `Deploy authenticated (public)`
- `Auth ready`
- `Agent JWT set`

### 5.5 Add the Cloudflare Tunnel route

In the Cloudflare dashboard, add a public hostname to the existing tunnel:

- Hostname: `paperclip.vidsikmultipurpose.com.np`
- Service: `http://paperclip:3100`

Open the URL. Before the first admin exists it shows "Paperclip is waiting on its first admin". That is expected.

---

## 6. First admin

In `public` mode, the browser "Claim this instance" button is disabled on purpose. The first admin is created with a one-time invite generated on the server.

The Paperclip CLI refuses to run without a config file, and the server (which reads environment variables only) never wrote one. The working approach is a temporary config file in `/tmp` inside the container, outside the data folder, used only for this one command. It holds no secrets. The database address comes from the container's own `DATABASE_URL`.

```bash
cd /home/rabikryadav/docker/paperclip

docker exec -i -u node paperclip sh -c 'mkdir -p /tmp/pcboot && cat > /tmp/pcboot/config.json' <<'EOF'
{
  "$meta": { "version": 1, "updatedAt": "2026-12-13T00:00:00.000Z", "source": "onboard" },
  "database": { "mode": "postgres" },
  "logging": { "mode": "file" },
  "telemetry": { "enabled": false },
  "server": {
    "deploymentMode": "authenticated",
    "exposure": "public",
    "bind": "lan",
    "host": "0.0.0.0",
    "port": 3100
  },
  "auth": {
    "baseUrlMode": "explicit",
    "publicBaseUrl": "https://paperclip.vidsikmultipurpose.com.np"
  }
}
EOF

docker exec -u node -w /app paperclip node cli/node_modules/tsx/dist/cli.mjs cli/src/index.ts auth bootstrap-ceo --config /tmp/pcboot/config.json --base-url https://paperclip.vidsikmultipurpose.com.np --expires-hours 2
```

The command prints an `Invite URL` that expires after 2 hours.

- **Treat the invite URL as a password.** Whoever opens it first becomes the admin. Never paste it into chats, issues or documentation.
- Open it in your browser and create the admin account with a strong, unique password.
- Check the result: `docker exec paperclip curl -s http://localhost:3100/api/health` should show `"bootstrapStatus":"ready"`.

Remove the temporary file afterwards:

```bash
docker exec paperclip rm -rf /tmp/pcboot
```

Notes:

- `node cli/node_modules/tsx/dist/cli.mjs ...` is used instead of `pnpm paperclipai ...` to avoid a Corepack download prompt.
- Running `paperclipai onboard --yes` for this purpose is not recommended here. It can start a second server inside the container and prefers a "trusted local" configuration.

---

## 7. Models and agents

Paperclip's onboarding screen offers only Claude and OpenAI (subscription or API key). Free models are possible through the **OpenCode** adapter. The Paperclip Docker image already includes the OpenCode CLI.

Verified on this server:

```bash
docker exec -u node paperclip opencode --version          # 1.19.6
docker exec -u node paperclip which opencode               # /usr/local/bin/opencode
docker exec -u node paperclip opencode models | head -40   # models starting with opencode/ include free ones
docker exec -u node -w /tmp paperclip opencode run -m opencode/deepseek-v4.1-flash-free "Reply with only the word OK"
```

The last command printed `OK`.

### Creating the agent (pending)

Create the agent from the **New agent** page with the adapter `opencode_local` instead of finishing the onboarding model screen:

```text
https://paperclip.vidsikmultipurpose.com.np/<COMPANY_PREFIX>/agents/new?adapterType=opencode_local
```

- `<COMPANY_PREFIX>` is the short code after the domain in the Paperclip address bar.
- The `adapterType` address parameter comes from reading Paperclip's source code and from community reports, not from official documentation. It may change.
- Model name: `opencode/deepseek-v4.1-flash-free` (the `provider/model` form).
- Leave any "dangerously skip permissions" option off.
- Use the form's test button before saving.

### Cautions

- Free model names change without notice. Re-run `opencode models` and pick a current `opencode/...-free` model.
- Free models are slower, weaker and rate-limited compared with paid ones.
- Free providers may use prompts for training. Do not give agents passwords, API keys or private data.
- Local models (Ollama) are not practical on this 4 GB server without a GPU.
- Agents run inside the Paperclip container (1 GiB limit). Watch `docker stats paperclip` and raise `mem_limit` if runs get killed.
- If paid keys are added later, put them in `.env` (`ANTHROPIC_API_KEY`, `OPENAI_API_KEY`) and set budgets in Paperclip first.

---

## 8. Verification checklist

```bash
cd /home/rabikryadav/docker/paperclip
docker compose ps
docker compose logs --tail 60 paperclip
docker exec paperclip curl -s http://localhost:3100/api/health; echo
docker exec postgres psql -U pgadmin -d paperclip -c '\dt' | head -15
docker stats --no-stream paperclip
```

- [x] Container is `Up` and not restarting
- [x] Banner shows `external-postgres`, `authenticated (public)`, `Auth ready`, `Agent JWT set`
- [x] `/api/health` returns `status: ok` and `bootstrapStatus: ready`
- [x] `\dt` lists Paperclip tables owned by `paperclip`
- [x] `https://paperclip.vidsikmultipurpose.com.np` loads
- [x] An OpenCode free model answers inside the container
- [ ] An agent runs successfully in the Paperclip UI
- [ ] Sign-up is blocked after `PAPERCLIP_AUTH_DISABLE_SIGN_UP=true`
- [ ] Hourly database backup files exist in `data/instances/default/data/backups`
- [ ] Cloudflare Access policy is active

---

## 9. Updating

Status: **not yet tested.** Read the release notes first (https://github.com/paperclipai/paperclip/releases). Paperclip applies database migrations automatically at startup, so take a backup first (see [section 10](#10-backup-and-restore)).

```bash
cd /home/rabikryadav/docker/paperclip
docker pull ghcr.io/paperclipai/paperclip:latest
DIGEST=$(docker inspect --format '{{index .RepoDigests 0}}' ghcr.io/paperclipai/paperclip:latest)
echo "$DIGEST"
cp docker-compose.yml docker-compose.yml.bak
sed -i "s|^    image: .*|    image: ${DIGEST}|" docker-compose.yml
docker compose config -q && echo "config OK"
docker compose up -d
docker compose logs --tail 60 paperclip
```

To roll back, restore `docker-compose.yml.bak` and run `docker compose up -d`. A database migration may not be reversible, so restore the pre-update database backup if the new version changed the schema. Update the digest in this README and the change history after a successful update.

---

## 10. Backup and restore

Status: **not yet tested.** Run one backup and one test restore before relying on these steps.

Paperclip also makes automatic database backups every 60 minutes, keeping 7 days, in `data/instances/default/data/backups` on the host (shown in the startup banner). They sit on the same disk as the live data, so they do not replace an off-disk backup.

A complete backup contains:

1. A dump of the `paperclip` database.
2. The `data/` folder, which includes the secrets key file in `data/instances/default/secrets/` that Paperclip uses to encrypt stored secrets. Its default name is `master.key`. Confirm with `ls data/instances/default/secrets`.
3. The real `.env` file.

Keep backups outside this repository, for example in `/home/rabikryadav/backups/paperclip/`, with restricted permissions.

### Back up

```bash
mkdir -p /home/rabikryadav/backups/paperclip
cd /home/rabikryadav/docker/paperclip

docker exec postgres pg_dump -U pgadmin -Fc paperclip > /home/rabikryadav/backups/paperclip/paperclip-database.dump

docker compose stop paperclip
tar -czf /home/rabikryadav/backups/paperclip/paperclip-data.tar.gz data
cp .env /home/rabikryadav/backups/paperclip/paperclip.env
docker compose start paperclip

chmod 700 /home/rabikryadav/backups/paperclip
chmod 600 /home/rabikryadav/backups/paperclip/*
ls -lh /home/rabikryadav/backups/paperclip
```

### Restore

Assumes the shared PostgreSQL is running and the `paperclip` database and user exist.

```bash
cd /home/rabikryadav/docker/paperclip
docker compose down

cp /home/rabikryadav/backups/paperclip/paperclip.env .env
chmod 600 .env

tar -xzf /home/rabikryadav/backups/paperclip/paperclip-data.tar.gz
chown -R 1000:1000 data

docker exec -i postgres pg_restore -U pgadmin -d paperclip \
  --clean --if-exists --no-owner --role=paperclip \
  < /home/rabikryadav/backups/paperclip/paperclip-database.dump

docker compose up -d
```

Verify with the [checklist](#8-verification-checklist).

---

## 11. Security

- **Internet-facing deployment.** Paperclip lets agents run code and use API keys. Treat the public URL as sensitive.
- **Sign-up.** Until `PAPERCLIP_AUTH_DISABLE_SIGN_UP=true` is set and the container recreated, anyone who reaches the login page can create an account. Set it after the first admin exists:

  ```bash
  cd /home/rabikryadav/docker/paperclip
  echo 'PAPERCLIP_AUTH_DISABLE_SIGN_UP=true' >> .env
  docker compose up -d
  ```

  Then confirm that creating a new account from a private browser window is refused.
- **Cloudflare Access.** Add an Access policy for `paperclip.vidsikmultipurpose.com.np` that only allows your own email address. This puts a second login in front of Paperclip's own.
- **Secrets.** `.env` is `chmod 600`. The three signing secrets are never regenerated. Never paste invite URLs, secrets or `.env` contents into chats, issues or documentation.
- **Database.** Paperclip has its own database user that can only access its own database. PostgreSQL is not published on any host port.
- **Network.** The container shares the `proxy` network with cloudflared and n8n.
- **Agents.** Do not hand agents credentials or private data, especially on free models. Set budgets before adding paid API keys.

---

## 12. Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `manifest unknown` for `ghcr.io/paperclipai/paperclip:sha-<commit>` | Commit-tagged images are not published for every commit. Use `latest`, `beta`, `nightly` or `canary` |
| Page says "Paperclip is waiting on its first admin" | Expected before the first admin exists. Follow [First admin](#6-first-admin). The browser claim is disabled in public mode |
| CLI error `No config found at /paperclip/instances/default/config.json` | The server runs from environment variables and writes no config file. Use the temporary config file in [First admin](#6-first-admin) |
| Corepack asks to download pnpm | Run the CLI with `node cli/node_modules/tsx/dist/cli.mjs ...` as shown in [First admin](#6-first-admin) |
| Startup banner shows `Agent JWT missing` | Set `PAPERCLIP_AGENT_JWT_SECRET` in `.env` and recreate the container |
| `EACCES` or permission errors on `/paperclip` | `data/` must be owned by UID 1000: `chown -R 1000:1000 data` |
| Startup seems stuck on first run | Migrations take about 3 minutes. Wait for "Server startup recovery complete". Do not restart |
| Health shows "No recent database backup was found" | Expected right after the first start. If it persists for several hours, check `data/instances/default/data/backups` and the container logs |
| Free model errors or rate limit | List current models with `opencode models` and switch to another `opencode/...-free` model |
| Database connection errors | Check that the shared PostgreSQL is healthy, that the container is on the `database` network, and that `PAPERCLIP_DB_PASSWORD` matches the `paperclip` database user. Changing `.env` does not change an existing database password. See the [PostgreSQL README](../postgres/README.md) for `ALTER ROLE` |

---

## 13. Repository rules for this folder

Commit:

- `docker-compose.yml`
- `.env.example`
- this `README.md`

Never commit:

- `.env`
- `data/` (contains the secrets key and the database backups)
- `src/`
- `*.bak`, `*.dump`, `*.sql`, backup archives
- invite URLs or tokens

Suggested `.gitignore` lines:

```text
.env
data/
src/
*.bak
*.dump
*.sql
*.tar.gz
```

---

## 14. Official documentation

- [Paperclip website and Docker guide](https://paperclip.ing/integrations/docker/)
- [Paperclip releases](https://github.com/paperclipai/paperclip/releases)
- [Paperclip repository](https://github.com/paperclipai/paperclip)

---

## 15. Change history

- 2026-12-13: Paperclip installed from the official image `ghcr.io/paperclipai/paperclip` (digest `sha256:587d4519...14f2`, application commit `89c6e38`) using the shared PostgreSQL. Exposed through Cloudflare Tunnel at `paperclip.vidsikmultipurpose.com.np`. First admin created. A free OpenCode model verified inside the container.