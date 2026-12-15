# Hermes Agent (standalone)

[Hermes Agent](https://hermes-agent.nousresearch.com/) by Nous Research, running as its own container so it can be used alone, from n8n, and from Paperclip.

- Dashboard: https://hermes.vidsikmultipurpose.com.np (Cloudflare Tunnel + Cloudflare Access + Hermes login)
- API (OpenAI-compatible): `http://hermes:8642/v1` — **internal Docker network only, never put it on the tunnel**
- Model provider: OpenRouter (free `:free` models, no paid key)

## Layout

```
/home/rabikryadav/docker/hermes/
├── docker-compose.yml
├── .env              # API_SERVER_KEY (not in git)
└── data/             # all Hermes state (not in git): config.yaml, .env, sessions, skills
```

`data/` holds your OpenRouter key, the dashboard password hash and all sessions. **Never commit it.** Back it up instead (see Backup).

## Requirements

- Docker with the external network `proxy` (shared with `cloudflared`, n8n, Paperclip)
- `cloudflared` running as a container on `proxy` (its IP is needed in step 6)
- An OpenRouter account and API key: https://openrouter.ai/keys
- About 1 GB free RAM (the compose file caps the container at 1 GB)

> **Careful with `~`.** If you work as `root`, `~` is `/root`, not `/home/rabikryadav`. Use full paths in every command below, or the setup wizard writes its files to the wrong folder.

## Install

### 1. Folder and API key

```bash
mkdir -p /home/rabikryadav/docker/hermes/data
cd /home/rabikryadav/docker/hermes
echo "API_SERVER_KEY=$(openssl rand -hex 32)" > .env
chmod 600 .env
```

Copy `docker-compose.yml` from this repo into the folder.

### 2. Setup wizard (one time)

```bash
docker run -it --rm \
  -v /home/rabikryadav/docker/hermes/data:/opt/data \
  nousresearch/hermes-agent setup
```

In the wizard:

1. Choose **Use my own API key or a subscription**
2. Provider: **OpenRouter**, paste the key
3. Model: pick one ending in `:free`

(Nous Portal only gives one small free model, so it is not used here.)

### 3. Start

```bash
cd /home/rabikryadav/docker/hermes
docker compose up -d
docker compose logs -f hermes     # Ctrl+C to leave; the container keeps running
```

The first start takes a few minutes (plugins and skills are installed).

### 4. Dashboard password

Hermes refuses to serve the dashboard on a network address without a login, so set one:

```bash
docker compose exec hermes hermes webapp password
docker compose restart hermes
```

User name is `admin`. The hash is stored in `data/config.yaml` under `dashboard.basic_auth`.

### 5. Check the model is set

The wizard may not set everything in the final data folder. Make sure:

```bash
docker compose exec hermes hermes config set model.provider openrouter
docker compose exec hermes hermes config set model.default "nvidia/nemotron-3.5-lightning:free"
grep -c '^OPENROUTER_API_KEY=.' data/.env      # must print 1
```

### 6. Tell Hermes it sits behind the domain

Find the cloudflared IP on the `proxy` network:

```bash
docker ps --format '{{.Names}}' | grep -i cloudflared
docker inspect -f '{{.NetworkSettings.Networks.proxy.IPAddress}}' <cloudflared-container-name>
```

Then (replace the IP with yours):

```bash
docker compose exec hermes hermes config set dashboard.public_url "https://hermes.vidsikmultipurpose.com.np"
docker compose exec hermes hermes config set dashboard.trusted_proxies '["172.18.0.2"]'
docker compose restart hermes
```

Wait about 3 minutes, then test locally:

```bash
curl -I http://127.0.0.1:9119      # expect: 302 ... location: /login
```

### 7. Cloudflare tunnel route

Zero Trust → Networks → Tunnels → your tunnel → Public hostname → Add:

| Field | Value |
|---|---|
| Subdomain | `hermes` |
| Domain | `vidsikmultipurpose.com.np` |
| Type | HTTP |
| URL | `hermes:9119` |

### 8. Cloudflare Access (do not skip)

Zero Trust → Access → Applications → Add → Self-hosted, same hostname, with a policy that allows only your email (one-time PIN). Without it the dashboard is protected by the Hermes password alone.

## Use from n8n / Paperclip

Both are on the `proxy` network, so they reach Hermes by container name:

- Base URL: `http://hermes:8642/v1`
- Auth header: `Authorization: Bearer <API_SERVER_KEY from .env>`
- Chat endpoint: `POST /v1/chat/completions`

In n8n use an HTTP Request node. In Paperclip use the `hermes_gateway` adapter. Hermes runs with the `local` terminal backend, so anything that can reach this API can run commands inside the Hermes container. Keep port 8642 off the internet and do not give Hermes credentials for other services.

## Free model limits

OpenRouter `:free` models are limited to about 20 requests/minute and 50 requests/day (1000/day after buying $10 of credits once). An agent uses several requests per task, so the daily limit runs out quickly. Options: add a second provider (e.g. Google Gemini API key) with `hermes model`, or top up OpenRouter once.

## Update

The compose file pins the image by digest. To update on purpose:

```bash
cd /home/rabikryadav/docker/hermes
docker pull nousresearch/hermes-agent:latest
docker image inspect nousresearch/hermes-agent:latest --format '{{index .RepoDigests 0}}'
# put the new digest in docker-compose.yml, then:
docker compose up -d
```

Back up `data/` first.

## Backup

```bash
cd /home/rabikryadav/docker/hermes
docker compose stop hermes
tar czf /home/rabikryadav/backups/hermes-$(date +%F).tar.gz data
docker compose start hermes
```

The archive contains secrets: keep it off GitHub.

## Rebuild from scratch

1. Install Docker, create the `proxy` network, start `cloudflared`
2. Restore `data/` from backup (or repeat steps 1–6)
3. Copy `docker-compose.yml`, recreate `.env`, run `docker compose up -d`
4. Check the tunnel route and the Access policy still exist

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Log says `Refusing to bind dashboard to 0.0.0.0` | No dashboard password yet. Run step 4. |
| `curl` gives "connection reset" / "empty reply" right after start | Dashboard still starting. Wait about 3 minutes. |
| `hermes config show` shows the wrong model, key count is 0 | Wizard ran with `~` as `/root`. Re-do steps 2 and 5 with full paths. |
| 502 from Cloudflare | Wrong URL in the route (must be `hermes:9119`), or Hermes still starting. |
| Login loops on the domain | `dashboard.public_url` missing, or cloudflared IP changed. Repeat step 6. |
| Log warns the API server is network-accessible with the `local` backend | Expected. Keep 8642 internal, see "Use from n8n / Paperclip". |
| Dashboard shows a "deprecated" banner | The Web Dashboard is being replaced by the gateway Webapp. On Docker, `hermes gateway migrate --backends --apply` does nothing; follow the manual steps in the Hermes docs when you are ready to move. |

## Notes

- `docker compose exec hermes hermes ...` runs any Hermes CLI command (`hermes model`, `hermes tools`, `hermes setup`).
- Files in `data/` are owned by uid 10000 (the container user), not by your login.
- Shared telemetry is switched off (`hermes setup telemetry` to change).