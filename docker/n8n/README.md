# n8n and Media Tools

Self-hosted automation platform powered by n8n, a shared PostgreSQL server, and an internal Media Tools API.

This deployment uses Docker Compose to manage two services:

- **n8n:** Workflow automation platform.
- **Media Tools:** Internal API for text-to-speech generation and FFmpeg media processing.

n8n stores its data in the **shared PostgreSQL server** documented in [`docker/postgres/`](../postgres/README.md). That server runs as its own Docker Compose project and also serves other applications.

Media Tools is a supporting service for n8n workflows. n8n and Media Tools are deployed together through the same Docker Compose configuration.

---

## Status

Last updated: 2026-12-12

| Item | Status | Notes |
|---|---|---|
| n8n connected to the shared PostgreSQL | Verified | Database migrations completed, editor reachable, owner account created, n8n tables present in the `n8n` database |
| Media Tools reachable from an n8n workflow | Verified | `GET http://media-tools:8000/health` |
| Backup and restore commands in this file | **Not yet tested** | Rewritten for the shared PostgreSQL. Run one backup and one test restore before relying on them |

---

## 1. Architecture

### Services

| Service | Purpose | Image / Build | Compose project |
|---|---|---|---|
| `n8n` | Workflow automation | `docker.n8n.io/n8nio/n8n:latest` | `docker/n8n` |
| `media-tools` | TTS and FFmpeg processing | Built locally from `../media-tools` | `docker/n8n` |
| `postgres` | Shared database server (database `n8n`) | `postgres:16-alpine` | [`docker/postgres`](../postgres/README.md) |

### Access and networking

| Component | Address | Access |
|---|---|---|
| n8n | `https://n8n.vidsikmultipurpose.com.np` | External through Cloudflare Tunnel |
| PostgreSQL | `postgres:5432` | Internal Docker network `database` |
| Media Tools | `http://media-tools:8000` | Internal Compose default network |

Network configuration:

- n8n connects to the Compose default network and the external Docker networks `proxy` and `database`.
- Media Tools connects to the Compose default network only.
- The shared PostgreSQL container connects to the external `database` network only.
- n8n communicates with PostgreSQL using the hostname `postgres` over the `database` network.
- n8n communicates with Media Tools using the hostname `media-tools` over the Compose default network.
- PostgreSQL and Media Tools are not exposed through public ports.
- Cloudflare Tunnel provides external access to n8n through the `proxy` network.

### Architecture diagram

```text
                       Internet
                          |
                 Cloudflare Tunnel
                          |
                  network: proxy
                          |
                         n8n
                  /               \
     network: database         network: default
            |                         |
   PostgreSQL (shared)            Media Tools
   postgres:5432                  media-tools:8000
   docker/postgres/               FastAPI + Edge TTS + FFmpeg
   (own data folder)
```

---

## 2. Directory Structure

The repository must preserve the following structure because the n8n Compose configuration builds Media Tools using the relative path `../media-tools`.

### GitHub repository

```text
docker/
├── media-tools/
│   ├── Dockerfile
│   ├── app.py
│   └── requirements.txt
│
├── postgres/
│   ├── README.md
│   ├── docker-compose.yml
│   └── .env.example
│
└── n8n/
    ├── README.md
    ├── docker-compose.yml
    └── .env.example
```

### Server deployment

```text
/home/rabikryadav/docker/
│
├── media-tools/
│   ├── Dockerfile
│   ├── app.py
│   └── requirements.txt
│
├── postgres/
│   ├── docker-compose.yml
│   ├── .env
│   └── data/
│
└── n8n/
    ├── docker-compose.yml
    ├── .env
    └── data/
```

### Persistent directories

| Directory | Purpose |
|---|---|
| `n8n/data/` | n8n application data and configuration |
| `n8n/.env` | Actual environment variables and secrets |
| `postgres/data/` | PostgreSQL database files (documented in the [PostgreSQL README](../postgres/README.md)) |

`n8n/data/` is bind-mounted persistent storage. Its contents survive ordinary container replacement and `docker compose down`. It must be owned by UID `1000` (see [section 7.2](#72-prepare-the-data-directory)).

n8n no longer has its own `postgres-data/` directory. The database files now live in `postgres/data/`.

**Important:** Never commit the actual `.env`, `n8n/data/`, or `postgres/data/` to GitHub.

---

## 3. Prerequisites

Before deploying, ensure the following are available:

- Ubuntu Server.
- Docker Engine.
- Docker Compose.
- External Docker networks named `proxy` and `database`.
- The shared PostgreSQL container running and healthy, with a database and user named `n8n` (see the [PostgreSQL README](../postgres/README.md)).
- Cloudflare Tunnel connected to the `proxy` network.
- Actual `.env` file containing the required credentials.
- Media Tools source files in the sibling `media-tools` directory.

Check Docker installation:

```bash
docker --version
docker compose version
```

Check existing Docker networks:

```bash
docker network ls
```

Create the external networks only if they do not already exist:

```bash
docker network create proxy
docker network create database
```

Do not recreate networks that already exist.

Check the shared PostgreSQL:

```bash
cd /home/rabikryadav/docker/postgres
docker compose ps
```

The status must show `healthy`.

---

## 4. Docker Compose Configuration

File: `docker/n8n/docker-compose.yml`

This Compose file manages n8n and Media Tools. PostgreSQL is not part of it.

```yaml
services:
  n8n:
    image: docker.n8n.io/n8nio/n8n:latest
    restart: unless-stopped
    depends_on:
      media-tools:
        condition: service_started
    environment:
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=${N8N_DB_PASSWORD}
      - N8N_ENCRYPTION_KEY=${N8N_ENCRYPTION_KEY}
      - N8N_HOST=n8n.vidsikmultipurpose.com.np
      - N8N_PROTOCOL=https
      - N8N_WEBHOOK_URL=https://n8n.vidsikmultipurpose.com.np/
      - N8N_PROXY_HOPS=1
      - GENERIC_TIMEZONE=Asia/Kathmandu
      - TZ=Asia/Kathmandu
      - EXECUTIONS_DATA_PRUNE=true
      - EXECUTIONS_DATA_MAX_AGE=168
    volumes:
      - ./data:/home/node/.n8n
    networks:
      - default
      - proxy
      - database
    mem_limit: 1536m

  media-tools:
    build: ../media-tools
    restart: unless-stopped
    mem_limit: 768m

networks:
  proxy:
    external: true

  database:
    external: true
```

### Configuration explanation

**n8n**

- Uses the official n8n Docker image.
- Connects to the shared PostgreSQL through the internal Docker hostname `postgres` on the `database` network.
- Uses its own database `n8n` and its own database user `n8n`. The user cannot access other applications' databases.
- Uses the persistent `./data` directory.
- Connects to the `proxy`, `database` and Compose default networks.
- Uses Kathmandu timezone.
- Uses Cloudflare Tunnel for external access.

**Media Tools**

- Builds its image from the sibling `../media-tools` directory.
- Runs the FastAPI application on port `8000`.
- Shares the Compose default network with n8n.
- Does not publish port `8000` on the host.
- Does not connect to the public `proxy` network.

**Startup dependency:** `service_started` only confirms that the Media Tools container has started. It does not guarantee that its API is ready. An API health check can be added to Compose in a future improvement.

**PostgreSQL dependency:** Docker Compose cannot make one project wait for another, so n8n has no `depends_on` entry for PostgreSQL. If PostgreSQL is not ready when n8n starts, n8n fails to connect and `restart: unless-stopped` retries until the database is available.

---

## 5. Environment Variables

File: `docker/n8n/.env`

The actual deployment `.env` file must contain:

```dotenv
N8N_DB_PASSWORD=password_of_the_n8n_database_user
N8N_ENCRYPTION_KEY=your_existing_n8n_encryption_key
```

The repository should contain only `.env.example`:

```dotenv
N8N_DB_PASSWORD=replace_with_the_n8n_database_user_password
N8N_ENCRYPTION_KEY=replace_with_your_existing_n8n_encryption_key
```

`N8N_DB_PASSWORD` must be the same value that was used when the `n8n` database user was created in the shared PostgreSQL. It is stored in `docker/postgres/.env` under the same name.

`POSTGRES_PASSWORD` is no longer used by n8n.

### Security requirements

- Never commit the actual `.env` file.
- Use a strong database password.
- Preserve the existing n8n encryption key.
- Never replace an existing production `.env` with `.env.example`.
- Store a secure backup of the original encryption key.
- Restrict access to the actual `.env` file.

Set file permissions:

```bash
chmod 600 /home/rabikryadav/docker/n8n/.env
```

**Critical:** n8n uses its encryption key to protect stored credentials. Losing or changing the original key can prevent access to encrypted credentials.

---

## 6. Media Tools

Media Tools is a custom FastAPI application that provides two main functions:

1. Text-to-speech generation using Edge TTS.
2. Audio and video processing using FFmpeg.

It is intended to be accessed internally by n8n workflows.

### 6.1 Dockerfile

File: `docker/media-tools/Dockerfile`

```dockerfile
FROM python:3.12-slim

RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY app.py .

CMD ["uvicorn", "app:app", "--host", "0.0.0.0", "--port", "8000"]
```

### 6.2 Python dependencies

File: `docker/media-tools/requirements.txt`

```text
fastapi
uvicorn
python-multipart
edge-tts
```

### 6.3 Application

File: `docker/media-tools/app.py`

The application provides:

| Method | Endpoint | Description |
|---|---|---|
| GET | `/health` | Checks API availability |
| POST | `/tts` | Converts text into an MP3 audio file |
| POST | `/ffmpeg` | Processes an uploaded media file |

### 6.4 Health endpoint

Request:

```http
GET http://media-tools:8000/health
```

Expected response:

```json
{
  "ok": true
}
```

### 6.5 Text-to-speech endpoint

Request:

```http
POST http://media-tools:8000/tts
Content-Type: application/json
```

Example request body:

```json
{
  "text": "Hello, this is a text to speech test.",
  "voice": "en-US-AriaNeural",
  "rate": "+0%",
  "volume": "+0%",
  "pitch": "+0Hz"
}
```

Parameters:

| Parameter | Required | Default | Description |
|---|---|---|---|
| `text` | Yes | None | Text to convert into speech |
| `voice` | No | `en-US-AriaNeural` | Edge TTS voice |
| `rate` | No | `+0%` | Speech rate |
| `volume` | No | `+0%` | Speech volume |
| `pitch` | No | `+0Hz` | Speech pitch |

The endpoint returns an MP3 file.

Edge TTS requires outbound internet connectivity.

### 6.6 FFmpeg endpoint

Request:

```http
POST http://media-tools:8000/ffmpeg
Content-Type: multipart/form-data
```

Form fields:

| Field | Required | Default | Description |
|---|---|---|---|
| `file` | Yes | None | Uploaded input media file |
| `args` | No | Empty | FFmpeg arguments |
| `ext` | No | `mp3` | Output file extension |

The API processes the uploaded file using FFmpeg and returns the generated output file.

The current implementation:

- Uses a maximum execution timeout of 600 seconds.
- Validates that the output extension contains only letters and numbers.
- Removes temporary files after processing.
- Returns an error if FFmpeg processing fails.

### 6.7 Access from n8n

Use the following base URL in n8n HTTP Request nodes:

```text
http://media-tools:8000
```

Examples:

```text
GET  http://media-tools:8000/health
POST http://media-tools:8000/tts
POST http://media-tools:8000/ffmpeg
```

Do not use `localhost` from inside n8n to access Media Tools. In a container, `localhost` refers to that same container.

### 6.8 Media Tools security

The current Media Tools application does not implement:

- API authentication.
- Explicit upload-size limits.
- Strict FFmpeg argument allowlisting.

The API must remain internal-only.

Security requirements:

- Do not publish port `8000` to the host.
- Do not attach Media Tools to the public `proxy` network.
- Do not expose its API directly to the internet.
- Restrict access to trusted internal services.
- Consider authentication, upload limits, and FFmpeg argument validation before allowing broader access.

---

## 7. Deployment

Run these commands on the Ubuntu server.

### 7.1 Make sure the shared PostgreSQL is running

```bash
cd /home/rabikryadav/docker/postgres
docker compose ps
```

The status must show `healthy`. If it is not running:

```bash
docker compose up -d
```

The `n8n` database and user must already exist. If they do not, create them first using the [PostgreSQL README](../postgres/README.md).

### 7.2 Prepare the data directory

n8n runs inside its container as user `node` (UID `1000`). The bind-mounted `data` directory must be owned by that user. If Docker creates `data` by itself on first start, it is owned by root and n8n crashes in a loop with `EACCES: permission denied, open '/home/node/.n8n/config'`.

```bash
cd /home/rabikryadav/docker/n8n
mkdir -p data
chown -R 1000:1000 data
```

Check the result:

```bash
ls -ld data
```

### 7.3 Validate the Compose configuration

```bash
cd /home/rabikryadav/docker/n8n
docker compose config --quiet
```

Resolve any configuration errors before proceeding. Use `--quiet`, because plain `docker compose config` prints secret values.

### 7.4 Build and start services

```bash
docker compose up -d --build
```

Docker Compose will:

1. Build the Media Tools image.
2. Start Media Tools.
3. Start n8n after Media Tools has started.

n8n then connects to the shared PostgreSQL. On the very first start with an empty database, n8n runs a long list of database migrations. This can take several minutes on the current hardware. **Do not stop or restart n8n while the log says "Migrations in progress".**

### 7.5 Check container status

```bash
docker compose ps
```

### 7.6 View logs

```bash
docker compose logs --tail=100
```

Follow logs continuously:

```bash
docker compose logs -f
```

Press `Ctrl+C` to stop following logs. The containers continue running.

---

## 8. Verification

Run these checks after deployment.

### 8.1 Check services

```bash
cd /home/rabikryadav/docker/postgres && docker compose ps
cd /home/rabikryadav/docker/n8n && docker compose ps
```

Confirm that the shared PostgreSQL is healthy and that n8n and Media Tools are running. n8n should show an uptime of more than a minute, not a few seconds.

### 8.2 Check the n8n database

```bash
docker exec postgres psql -U pgadmin -d n8n -c '\dt' | head -20
```

Expected result: a list of tables owned by `n8n`. An empty result ("Did not find any relations") means n8n has not completed its first start yet.

### 8.3 Check Media Tools

Run the health check from the n8n container:

```bash
docker compose exec n8n node -e "fetch('http://media-tools:8000/health').then(r => r.text()).then(console.log).catch(e => { console.error(e); process.exit(1); })"
```

Expected response:

```json
{"ok":true}
```

### 8.4 Check n8n logs

```bash
docker compose logs --since 5m n8n
```

Expected: the database migrations finish and the log shows that the editor is accessible at `https://n8n.vidsikmultipurpose.com.np`. Check for database connection errors or startup failures.

### 8.5 Check public access

Open:

https://n8n.vidsikmultipurpose.com.np

Confirm that the n8n login page loads successfully.

---

## 9. Maintenance

Run maintenance commands from:

```bash
cd /home/rabikryadav/docker/n8n
```

### Check service status

```bash
docker compose ps
```

### View logs

```bash
docker compose logs --tail=100
```

### Restart all services

```bash
docker compose restart
```

### Restart individual services

```bash
docker compose restart n8n
docker compose restart media-tools
```

The shared PostgreSQL is restarted from its own folder (`docker/postgres`). Restarting it briefly interrupts n8n and every other application using it.

### Stop services

```bash
docker compose down
```

This removes the n8n and Media Tools containers and the Compose-created network, but preserves the bind-mounted `data` directory. It does not stop the shared PostgreSQL.

**Do not use `docker compose down -v` as a routine shutdown command.**

### Update images and rebuild

```bash
docker compose pull
docker compose up -d --build
```

Back up important data before production updates. Review compatibility when changing application versions.

The `latest` n8n image tag can introduce new versions automatically when pulled. Consider pinning a tested version for predictable production deployments.

PostgreSQL updates are handled in the [PostgreSQL README](../postgres/README.md).

### Check resource usage

```bash
docker stats
```

### Check disk usage

```bash
df -h
```

---

## 10. Resource Allocation

Current container memory limits:

| Service | Memory limit | Compose project |
|---|---:|---|
| n8n | 1536 MB | `docker/n8n` |
| Media Tools | 768 MB | `docker/n8n` |
| Shared PostgreSQL | 512 MB | `docker/postgres` |
| **Total** | **2816 MB (2.75 GiB)** | |

These are maximum container memory limits, not reserved memory.

The server has 4 GB of physical RAM. Ubuntu, Docker, Cloudflare Tunnel, MySQL, and other running services also require memory. Every application added to the shared PostgreSQL increases its memory use.

Monitor actual usage before increasing limits or deploying additional services.

Useful commands:

```bash
free -h
```

```bash
docker stats
```

```bash
docker compose top
```

---

## 11. Backup

Status: **not yet tested.** Run a backup and a test restore before relying on these steps.

A complete n8n backup should include:

1. Dump of the `n8n` database from the shared PostgreSQL.
2. n8n application data.
3. Actual `.env` file, including the original encryption key.
4. Compose configuration and Media Tools source files, maintained in GitHub.

Keep backups outside the live deployment directories and protect them from unauthorized access. Backing up the whole PostgreSQL server (all applications and database users) is described in the [PostgreSQL README](../postgres/README.md).

### 11.1 Create the backup directory

```bash
mkdir -p /home/rabikryadav/backups/n8n
```

### 11.2 Navigate to the deployment directory

```bash
cd /home/rabikryadav/docker/n8n
```

### 11.3 Stop n8n

```bash
docker compose stop n8n
```

The shared PostgreSQL keeps running so the database can be exported.

### 11.4 Back up the n8n database

```bash
docker exec postgres pg_dump -U pgadmin -Fc n8n \
  > /home/rabikryadav/backups/n8n/n8n-database.dump
```

This creates a compressed dump in PostgreSQL custom format. It is restored with `pg_restore`, not `psql`.

### 11.5 Back up n8n application data

```bash
tar -czf /home/rabikryadav/backups/n8n/n8n-data.tar.gz \
  -C /home/rabikryadav/docker/n8n data
```

### 11.6 Back up environment variables

```bash
cp /home/rabikryadav/docker/n8n/.env \
  /home/rabikryadav/backups/n8n/n8n.env
```

### 11.7 Restart n8n

```bash
docker compose start n8n
```

### 11.8 Restrict backup permissions

```bash
chmod 700 /home/rabikryadav/backups/n8n
chmod 600 /home/rabikryadav/backups/n8n/*
```

### 11.9 Verify backup files

```bash
ls -lh /home/rabikryadav/backups/n8n
```

Check that the database dump is non-empty:

```bash
test -s /home/rabikryadav/backups/n8n/n8n-database.dump \
  && echo "Database dump exists and is non-empty"
```

A non-empty file does not guarantee a valid backup. Periodically test restoration in a separate environment.

**Important:** Do not simply copy a live PostgreSQL data directory as a database backup. Use PostgreSQL backup tools such as `pg_dump`.

---

## 12. Restore

The following procedure restores n8n into the shared PostgreSQL on a deployment where:

- the shared PostgreSQL is running and healthy,
- the `n8n` database user and `n8n` database exist (see the [PostgreSQL README](../postgres/README.md)),
- the n8n `data/` directory is empty or can be replaced.

**Do not run this procedure against an existing installation without a verified backup and a recovery plan.** It overwrites the current contents of the `n8n` database.

### 12.1 Stop services

```bash
cd /home/rabikryadav/docker/n8n
docker compose down
```

### 12.2 Restore the original environment file

```bash
cp /home/rabikryadav/backups/n8n/n8n.env \
  /home/rabikryadav/docker/n8n/.env

chmod 600 /home/rabikryadav/docker/n8n/.env
```

The original `N8N_ENCRYPTION_KEY` must be preserved. `N8N_DB_PASSWORD` must match the password of the `n8n` database user in the PostgreSQL that is being restored into. If it does not, update the `.env` value or change the user's password (see [Troubleshooting](#13-troubleshooting)).

### 12.3 Restore n8n application data

Ensure the target `data/` directory is empty before extraction.

```bash
tar -xzf /home/rabikryadav/backups/n8n/n8n-data.tar.gz \
  -C /home/rabikryadav/docker/n8n

chown -R 1000:1000 /home/rabikryadav/docker/n8n/data
```

### 12.4 Restore the database

```bash
docker exec -i postgres pg_restore -U pgadmin -d n8n \
  --clean --if-exists --no-owner --role=n8n \
  < /home/rabikryadav/backups/n8n/n8n-database.dump
```

`--clean --if-exists` replaces existing objects in the `n8n` database. `--no-owner --role=n8n` makes the restored objects belong to the `n8n` user.

### 12.5 Start all services

```bash
cd /home/rabikryadav/docker/n8n
docker compose up -d --build
```

### 12.6 Verify restoration

```bash
docker compose ps
docker compose logs --tail=100
```

Open the n8n URL and verify that workflows and stored credentials are accessible.

---

## 13. Troubleshooting

### n8n cannot connect to PostgreSQL

Check the shared PostgreSQL status and logs:

```bash
cd /home/rabikryadav/docker/postgres
docker compose ps
docker compose logs --tail=100 postgres
```

Check that the `n8n` database exists:

```bash
docker exec postgres psql -U pgadmin -d postgres -c '\l'
```

Check the n8n side:

- n8n must have `database` in its `networks` list.
- `DB_POSTGRESDB_HOST` must be exactly `postgres`.
- `N8N_DB_PASSWORD` in `docker/n8n/.env` must match the password of the `n8n` database user.

Changing a password in `.env` does not automatically change the password of an existing PostgreSQL user. To set it to the value in `docker/postgres/.env`:

```bash
cd /home/rabikryadav/docker/postgres
set -a; source .env; set +a
docker exec -i postgres psql -U pgadmin -d postgres -v ON_ERROR_STOP=1 -v p="$N8N_DB_PASSWORD" <<'SQL'
ALTER ROLE n8n PASSWORD :'p';
SQL
```

Then restart n8n:

```bash
cd /home/rabikryadav/docker/n8n
docker compose restart n8n
```

### n8n restarts in a loop with `EACCES: permission denied, open '/home/node/.n8n/config'`

The `data/` directory is not writable by the n8n container user. Fix the ownership:

```bash
cd /home/rabikryadav/docker/n8n
docker compose stop n8n
chown -R 1000:1000 data
docker compose up -d
```

Old crash messages stay in `docker compose logs`. To see only recent output, use `docker compose logs --since 2m n8n`.

### n8n is slow to start after a fresh database

On the first start with an empty database, n8n runs many migrations and logs "Migrations in progress, please do NOT stop the process". This can take several minutes. Wait until the log shows that the editor is accessible.

### n8n logs a PostgreSQL version warning

n8n currently logs that PostgreSQL 16 is outside its supported range and receives compatibility support only, and recommends PostgreSQL 17 or newer. n8n runs normally. The PostgreSQL version is managed in `docker/postgres`.

### n8n cannot access Media Tools

Check Media Tools status:

```bash
docker compose ps media-tools
```

Check its logs:

```bash
docker compose logs --tail=100 media-tools
```

Test connectivity:

```bash
docker compose exec n8n node -e "fetch('http://media-tools:8000/health').then(r => r.text()).then(console.log).catch(console.error)"
```

Confirm that n8n and Media Tools share the Compose default network.

### Text-to-speech requests fail

Check Media Tools logs:

```bash
docker compose logs --tail=100 media-tools
```

Verify outbound internet connectivity and Edge TTS availability.

### FFmpeg requests fail

Check the Media Tools logs and returned FFmpeg error.

Verify:

- The uploaded file is valid.
- The output extension is supported.
- The FFmpeg arguments are valid.
- The request completes within the 600-second timeout.

### n8n is unavailable through the domain

Check n8n logs:

```bash
docker compose logs --tail=100 n8n
```

Check the Cloudflare Tunnel container and logs from its deployment directory.

Verify the public hostname and tunnel service destination.

### Disk space is running low

```bash
df -h
```

Check Docker disk usage:

```bash
docker system df
```

Do not delete persistent application directories or database data directories as a cleanup shortcut.

---

## 14. Security Checklist

- [ ] Actual `.env` is excluded from Git.
- [ ] `.env` permissions are restricted.
- [ ] Original n8n encryption key is backed up securely.
- [ ] PostgreSQL is not exposed through a host port.
- [ ] n8n uses its own database user that can only access its own database.
- [ ] Media Tools is not exposed through a host port.
- [ ] Media Tools is not connected to the public proxy network.
- [ ] Media Tools is accessible only through trusted internal services.
- [ ] Persistent application data is stored outside containers.
- [ ] Database backups are stored outside the live deployment directory.
- [ ] Backups and credentials are never committed to GitHub.
- [ ] Container resource and disk usage are monitored.
- [ ] Production updates are backed up and reviewed.

---

## 15. Official Documentation

- [n8n Documentation](https://docs.n8n.io/)
- [n8n Docker Compose Installation](https://docs.n8n.io/hosting/installation/server-setups/docker-compose/)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [FastAPI Documentation](https://fastapi.tiangolo.com/)
- [FFmpeg Documentation](https://ffmpeg.org/documentation.html)
- [Edge TTS GitHub Repository](https://github.com/rany2/edge-tts)

---

## 16. Change History

- 2026-12-12: n8n moved from its own bundled PostgreSQL container to the shared PostgreSQL in `docker/postgres`. The `postgres` service and `postgres-data/` directory were removed from this Compose project. `POSTGRES_PASSWORD` was replaced by `N8N_DB_PASSWORD`. The `data/` directory ownership requirement (UID 1000) was added. Backup and restore steps were rewritten for the shared PostgreSQL.

---

**Repository directory:** `docker/n8n/`

**Server deployment directory:** `/home/rabikryadav/docker/n8n/`

**Related source directories:** `docker/media-tools/`, `docker/postgres/`

**Deployment method:** Docker Compose