# n8n and Media Tools

Self-hosted automation platform powered by n8n, a shared PostgreSQL server, and an internal Media Tools API.

This deployment uses Docker Compose to manage two services:

- **n8n:** Workflow automation platform.
- **Media Tools:** Internal API for text-to-speech generation and FFmpeg media processing.

n8n stores its data in the **shared PostgreSQL server** documented in [`docker/postgres/`](../postgres/README.md). That server runs as its own Docker Compose project and also serves other applications.

Media Tools is a supporting service for n8n workflows. n8n and Media Tools are deployed together through the same Docker Compose configuration.

---

## Status

Last updated: 2026-12-18

| Item | Status | Notes |
|---|---|---|
| n8n connected to the shared PostgreSQL | Verified | Database migrations completed, editor reachable, n8n tables present |
| Media Tools API health endpoint | Verified | `GET http://media-tools:8000/health` |
| n8n-to-Media Tools connectivity | Verified | n8n container can reach Media Tools over the Compose default network |
| Shell execution endpoint | Verified | `POST /sh` successfully executed a test command |
| Edge TTS generation | Verified | Nepali MP3 and SRT files generated successfully |
| FFmpeg conversion and video generation | Pending | To be tested through n8n workflows |
| Video downloading | Pending | To be tested through n8n workflows |
| Backup and restore commands | Not yet tested | Run a backup and test restore before relying on them |

---

## 1. Architecture

### Services

| Service | Purpose | Image / Build | Compose project |
|---|---|---|---|
| `n8n` | Workflow automation and job orchestration | `docker.n8n.io/n8nio/n8n:latest` | `docker/n8n` |
| `media-tools` | Internal shell execution service with media-processing tools | Built locally from `../media-tools` | `docker/n8n` |
| `postgres` | Shared database server (database `n8n`) | `postgres:16-alpine` | [`docker/postgres`](../postgres/README.md) |

Media Tools provides the execution environment. n8n controls the workflow, commands, input files, output paths, and processing options.

### Access and networking

| Component | Address | Access |
|---|---|---|
| n8n | `https://n8n.vidsikmultipurpose.com.np` | External through Cloudflare Tunnel |
| PostgreSQL | `postgres:5432` | Internal Docker network `database` |
| Media Tools | `http://media-tools:8000` | Internal Compose default network |
| Shared media directory | `/files` | Shared bind mount inside n8n and Media Tools |

Network configuration:

- n8n connects to the Compose default network and the external Docker networks `proxy` and `database`.
- Media Tools connects to the Compose default network only.
- The shared PostgreSQL container connects to the external `database` network only.
- n8n communicates with PostgreSQL using the hostname `postgres` over the `database` network.
- n8n communicates with Media Tools using the hostname `media-tools` over the Compose default network.
- n8n and Media Tools share the host media directory through `/files`.
- Media Tools does not connect to the public `proxy` network.
- PostgreSQL and Media Tools are not exposed through public host ports.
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
                    /       |       \
                   /        |        \
       network: database   |    network: default
                 |         |          |
          PostgreSQL       |      Media Tools
          postgres:5432    |      media-tools:8000
          shared DB        |      FastAPI + /sh
                           |
                    Shared filesystem
                           |
                 /home/rabikryadav/media
                           |
                       /files
                  (n8n + Media Tools)

Media Tools execution environment:
  - Edge TTS
  - FFmpeg
  - yt-dlp
  - Deno
  - Other installed shell utilities
```

## 2. Directory Structure

The repository must preserve the following structure because the n8n Compose configuration builds Media Tools using the relative path `../media-tools`.

### GitHub repository

```text
docker/
├── media-tools/
│   ├── Dockerfile
│   ├── app.py
│   ├── requirements.txt
│   └── scripts/
│       ├── README.md
│       ├── convert-media.sh
│       ├── download-video.sh
│       ├── generate-tts.sh
│       └── generate-video.sh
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
│   ├── requirements.txt
│   └── scripts/
│       ├── README.md
│       ├── convert-media.sh
│       ├── download-video.sh
│       ├── generate-tts.sh
│       └── generate-video.sh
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

/home/rabikryadav/media/
└── Shared input, output, download and processing files
```

### Persistent directories

| Directory | Purpose |
|---|---|
| `n8n/data/` | n8n application data and configuration |
| `n8n/.env` | Actual environment variables and secrets |
| `postgres/data/` | PostgreSQL database files (documented in the [PostgreSQL README](../postgres/README.md)) |
| `/home/rabikryadav/media/` | Shared media storage mounted as `/files` inside n8n and Media Tools |

`n8n/data/` is bind-mounted persistent storage. Its contents survive ordinary container replacement and `docker compose down`. It must be owned by UID `1000` (see [section 7.2](#72-prepare-the-data-directory)).

n8n no longer has its own `postgres-data/` directory. The database files now live in `postgres/data/`.

Media files are stored outside the containers. Both n8n and Media Tools access the same host directory through the `/files` bind mount. Large media files should not be transferred through HTTP requests; pass their file paths to Media Tools instead.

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
        condition: service_healthy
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
      - NODES_EXCLUDE=[]
      - N8N_RESTRICT_FILE_ACCESS_TO=/files
      - N8N_DEFAULT_BINARY_DATA_MODE=filesystem
    volumes:
      - ./data:/home/node/.n8n
      - /home/rabikryadav/media:/files
    extra_hosts:
      - "host.docker.internal:host-gateway"
    networks:
      - default
      - proxy
      - database
    mem_limit: 1536m

    media-tools:
    build: ../media-tools
    restart: unless-stopped
    user: "1000:1000"
    environment:
      - HOME=/tmp
      - XDG_CACHE_HOME=/tmp/.cache
      - DENO_DIR=/tmp/deno
      - SH_MAX_JOBS=1
    volumes:
      - /home/rabikryadav/media:/files
      - ../media-tools/scripts:/scripts:ro
    healthcheck:
      test:
        - CMD
        - python
        - -c
        - "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health')"
      interval: 30s
      timeout: 5s
      retries: 5
      start_period: 20s
    mem_limit: 1024m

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
- Runs a FastAPI application on port `8000`.
- Provides a private shell execution endpoint at `POST /sh`.
- Shares the `/files` directory with n8n.
- Mounts shell scripts from `../media-tools/scripts` at `/scripts` as read-only.
- Runs as UID/GID `1000:1000`, not as root.
- Includes Edge TTS, FFmpeg, yt-dlp, Deno, and supporting command-line utilities.
- Uses `SH_MAX_JOBS=1` to limit simultaneous locked jobs.
- Has a health check that checks the `/health` endpoint.
- Uses a maximum memory limit of `1024 MB`.
- Does not publish port `8000` on the host.
- Does not connect to the public `proxy` network.

**Startup dependency:** n8n uses `condition: service_healthy` for Media Tools. Compose waits for the Media Tools health check to pass before starting n8n.

**PostgreSQL dependency:** Docker Compose cannot make one project wait for another, so n8n has no `depends_on` entry for PostgreSQL. If PostgreSQL is not ready when n8n starts, n8n retries its connection according to its normal restart behavior.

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

Media Tools is a private shell execution service built with FastAPI. It provides an execution environment for commands and scripts initiated by n8n workflows.

Instead of implementing a separate HTTP endpoint for every media operation, Media Tools exposes a general-purpose shell execution endpoint.

n8n controls:

- Input file paths and directories.
- Output directories and filenames.
- Commands and scripts to execute.
- Processing options and parameters.
- Workflow logic and execution order.

Media Tools provides the installed software, shared filesystem, and execution API.

### 6.1 Installed tools

The Media Tools Docker image includes:

| Tool | Purpose |
|---|---|
| Python 3.12 | FastAPI application runtime and supporting scripts |
| FastAPI | Internal HTTP API |
| Uvicorn | ASGI server |
| Edge TTS | Text-to-speech generation |
| FFmpeg | Audio and video processing |
| yt-dlp | Authorized video and media downloads |
| Deno | JavaScript runtime used by yt-dlp |
| Node.js | Additional runtime/helper support |
| bc | Command-line calculations |
| Shell utilities | General-purpose script execution |

### 6.2 API endpoints

| Method | Endpoint | Description |
|---|---|---|
| GET | `/health` | Checks API availability |
| GET | `/versions` | Returns installed tool versions and service information |
| POST | `/sh` | Executes a shell command or script |

Base URL from n8n:

```text
http://media-tools:8000
```

### 6.3 Health endpoint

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

### 6.4 Versions endpoint

Request:

```http
GET http://media-tools:8000/versions
```

Returns information about installed versions of:

- yt-dlp
- FFmpeg
- Deno
- Edge TTS

It also reports the media directory and configured maximum number of heavy jobs.

### 6.5 Shell execution endpoint

Request:

```http
POST http://media-tools:8000/sh
Content-Type: application/json
```

Example request body:

```json
{
  "cmd": "sh /scripts/generate-tts.sh",
  "cwd": "/files",
  "timeout": 180,
  "lock": true,
  "env": {
    "OUTPUT_DIR": "/files/downloads/test",
    "BASENAME": "test-nepali",
    "TEXT": "नमस्कार! यो अडियो परीक्षण हो।",
    "VOICE": "ne-NP-HemkalaNeural",
    "SAVE_TEXT": "true"
  }
}
```

Request parameters:

| Parameter | Required | Default | Description |
|---|---|---|---|
| `cmd` | Yes | None | Shell command or script to execute |
| `cwd` | No | `/files` | Working directory; must be inside `/files` |
| `timeout` | No | `3600` seconds | Maximum execution time |
| `lock` | No | `true` | Whether execution must acquire the shared job semaphore |
| `env` | No | `{}` | Environment variables passed to the command |

The `env` object allows n8n to pass dynamic values such as text, file paths, filenames, voice settings, and processing options without inserting those values directly into the shell command.

### 6.6 Execution response

The endpoint returns structured JSON containing:

| Field | Description |
|---|---|
| `ok` | Whether the command completed successfully |
| `returncode` | Shell process exit code |
| `timed_out` | Whether execution exceeded the timeout |
| `duration_seconds` | Execution duration |
| `stdout` | Standard output, limited to the last 20,000 characters |
| `stderr` | Standard error, limited to the last 5,000 characters |

Example:

```json
{
  "ok": true,
  "returncode": 0,
  "timed_out": false,
  "duration_seconds": 0.0,
  "stdout": "Media Tools execution successful\n",
  "stderr": ""
}
```

A command returning a non-zero exit code indicates failure. n8n workflows should inspect the response before proceeding to subsequent steps.

### 6.7 Available shell scripts

Scripts are stored in:

```text
docker/media-tools/scripts/
```

They are mounted read-only inside the container at:

```text
/scripts/
```

| Script | Purpose |
|---|---|
| `generate-tts.sh` | Generates MP3 narration and SRT subtitles using Edge TTS |
| `generate-video.sh` | Creates video output using FFmpeg, images, audio, subtitles, and optional overlays or logos |
| `convert-media.sh` | Converts or processes media files using FFmpeg |
| `download-video.sh` | Downloads authorized media using yt-dlp |

See [`docker/media-tools/scripts/README.md`](../media-tools/scripts/README.md) for script parameters, required environment variables, and usage examples.

### 6.8 Shared media storage

The host directory:

```text
/home/rabikryadav/media/
```

is mounted inside both n8n and Media Tools as:

```text
/files
```

Example:

| Host path | Container path |
|---|---|
| `/home/rabikryadav/media/downloads/` | `/files/downloads/` |
| `/home/rabikryadav/media/assets/` | `/files/assets/` |

Both containers access the same underlying files.

Large files should be processed directly through the shared filesystem. Do not transfer large video or audio files through HTTP request bodies when a shared path can be used.

### 6.9 Execution and concurrency

Media Tools supports two execution modes:

- `lock: true`: Acquires the shared execution semaphore before running a command. Use this for heavy operations such as video generation, conversion, and large downloads.
- `lock: false`: Runs without acquiring the shared semaphore. Use this for short, lightweight operations when appropriate.

The configured `SH_MAX_JOBS=1` allows only one locked job at a time.

This is intentional because the server has limited memory and processing resources. Avoid running multiple heavy media jobs simultaneously.

### 6.10 Media Tools security

The `/sh` endpoint can execute arbitrary shell commands. It is a powerful internal service and must be treated as a security-sensitive component.

Security requirements:

- Do not publish port `8000` to the host.
- Do not attach Media Tools to the public `proxy` network.
- Do not expose the API directly to the internet.
- Keep access restricted to trusted internal services, particularly n8n.
- Keep the Media Tools container running as a non-root user.
- Use the `env` object for dynamic workflow values instead of interpolating external text into shell command strings.
- Do not put untrusted external content into `cmd`.
- Validate file paths and workflow inputs before executing commands.
- Keep scripts mounted read-only inside the container.

The API validates the working directory (`cwd`) to keep it inside `/files`. This does not restrict every filesystem operation that a shell command can perform. The working-directory check is not a complete filesystem sandbox.

The non-root container user reduces risk but does not make arbitrary shell execution safe. Only trusted internal workflows should be allowed to call this endpoint.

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
3. Wait for its `/health` endpoint to pass the configured health check.
4. Start n8n after Media Tools becomes healthy.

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

### 8.4 Check installed tools

Run from the n8n deployment directory:

```bash
docker compose exec media-tools python -c "import urllib.request; print(urllib.request.urlopen('http://127.0.0.1:8000/versions').read().decode())"
```

Confirm that the expected tools and versions are reported.

### 8.5 Check shell execution

Run this request from the n8n container:

```bash
docker compose exec n8n node -e "
fetch('http://media-tools:8000/sh', {
  method: 'POST',
  headers: {'Content-Type': 'application/json'},
  body: JSON.stringify({
    cmd: 'echo Media Tools execution successful',
    cwd: '/files',
    timeout: 30,
    lock: false
  })
})
.then(async r => {
  console.log('HTTP Status:', r.status);
  console.log(await r.text());
})
.catch(e => {
  console.error(e);
  process.exit(1);
});
"
```

Expected response:

```json
{
  "ok": true,
  "returncode": 0,
  "timed_out": false,
  "stdout": "Media Tools execution successful\n",
  "stderr": ""
}
```

### 8.6 Check shared filesystem access

Confirm that both containers can access the shared media directory:

```bash
docker compose exec n8n ls -ld /files
docker compose exec media-tools ls -ld /files
```

Confirm that Media Tools can access the mounted scripts:

```bash
docker compose exec media-tools ls -l /scripts
```

### 8.7 Check n8n logs

Use the existing n8n log verification instructions from the previous subsection, with the updated numbering.

### 8.8 Check public access

Use the existing public n8n URL verification instructions from the previous subsection, with the updated numbering.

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
| Media Tools | 1024 MB | `docker/n8n` |
| Shared PostgreSQL | 512 MB | `docker/postgres` |
| **Total** | **3072 MB (3 GiB)** | |

These are maximum container memory limits, not reserved memory.

The server has 4 GB of physical RAM. Ubuntu, Docker, Cloudflare Tunnel, MySQL, and other running services also require memory. The configured limits do not guarantee that all services can safely use their maximum memory simultaneously.

Media Tools uses `SH_MAX_JOBS=1` to restrict simultaneous locked operations. This helps avoid excessive resource consumption during media processing.

Monitor actual usage before increasing limits or deploying additional services.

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

### Shell execution requests fail

Check Media Tools logs:

```bash
docker compose logs --tail=100 media-tools
```

Check the API health endpoint:

```bash
docker compose exec n8n node -e "fetch('http://media-tools:8000/health').then(r => r.text()).then(console.log).catch(console.error)"
```

Check the `/sh` response for:

- Non-zero `returncode`.
- `timed_out: true`.
- Error details in `stderr`.

Verify that the requested script exists inside `/scripts` and that the working directory exists inside `/files`.

### Media Tools container is unhealthy

Check container status:

```bash
docker compose ps media-tools
```

Inspect health information:

```bash
docker inspect n8n-media-tools-1 --format '{{json .State.Health}}'
```

Check application logs:

```bash
docker compose logs --tail=100 media-tools
```

Verify that the FastAPI application is listening on port `8000` and that the `/health` endpoint responds.

### Shell scripts cannot find input or output files

Check that both containers share the same `/files` mount:

```bash
docker compose exec n8n ls -ld /files
docker compose exec media-tools ls -ld /files
```

Verify the paths passed by n8n. Remember that host paths such as `/home/rabikryadav/media/...` must be referenced inside containers as `/files/...`.

### Permission denied when creating media files

Media Tools runs as UID/GID `1000:1000`.

Check ownership and permissions on the host:

```bash
ls -ld /home/rabikryadav/media
```

If necessary, correct ownership:

```bash
sudo chown -R rabikryadav:rabikryadav /home/rabikryadav/media
```

### Media processing jobs time out

Check the `timeout` value in the n8n HTTP Request node.

Inspect Media Tools logs and the returned `stderr`.

Increase the timeout only when the operation genuinely needs more time. Keep the server's memory and processing limitations in mind.

### Video generation or conversion fails

Inspect the returned shell execution response and Media Tools logs.

Verify:

- All input files exist under `/files`.
- The output directory is writable.
- FFmpeg arguments and filter settings are valid.
- Required fonts and other assets are available.
- The execution timeout is sufficient.
- Available disk space and memory are adequate.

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
- [ ] Media Tools `/sh` endpoint is accessible only through the internal Docker network.
- [ ] Media Tools runs as UID/GID `1000:1000`.
- [ ] Media Tools scripts are mounted read-only.
- [ ] n8n passes dynamic values through the `env` object.
- [ ] Untrusted external text is never inserted directly into shell commands.
- [ ] Heavy processing uses `lock: true`.
- [ ] Shared media storage permissions are restricted to trusted users and services.

---

## 15. Official Documentation

- [n8n Documentation](https://docs.n8n.io/)
- [n8n Docker Compose Installation](https://docs.n8n.io/hosting/installation/server-setups/docker-compose/)
- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [Docker Compose Documentation](https://docs.docker.com/compose/)
- [FastAPI Documentation](https://fastapi.tiangolo.com/)
- [FFmpeg Documentation](https://ffmpeg.org/documentation.html)
- [Edge TTS GitHub Repository](https://github.com/rany2/edge-tts)
- [yt-dlp Documentation](https://github.com/yt-dlp/yt-dlp)
- [Deno Documentation](https://docs.deno.com/)

---

## 16. Change History

- 2026-12-18: Reworked Media Tools into a general-purpose internal shell execution service. Added the `/sh` and `/versions` endpoints, shared `/files` storage, read-only script mounting, Edge TTS, FFmpeg, yt-dlp, Deno, and shell utility support. Added TTS generation, video generation, media conversion, and video download scripts. Added a Media Tools health check, non-root execution, and single-job concurrency control. Updated n8n file access, binary-data configuration, deployment, verification, security, and resource documentation.

- 2026-12-12: n8n moved from its own bundled PostgreSQL container to the shared PostgreSQL in `docker/postgres`. The `postgres` service and `postgres-data/` directory were removed from this Compose project. `POSTGRES_PASSWORD` was replaced by `N8N_DB_PASSWORD`. The `data/` directory ownership requirement (UID 1000) was added. Backup and restore steps were rewritten for the shared PostgreSQL.

---

**Repository directory:** `docker/n8n/`

**Server deployment directory:** `/home/rabikryadav/docker/n8n/`

**Related source directories:** `docker/media-tools/`, `docker/postgres/`

**Deployment method:** Docker Compose