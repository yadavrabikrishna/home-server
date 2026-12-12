# n8n and Media Tools

Self-hosted automation platform powered by n8n, PostgreSQL, and an internal Media Tools API.

This deployment uses Docker Compose to manage three services:

- **n8n:** Workflow automation platform.
- **PostgreSQL:** Database used by n8n.
- **Media Tools:** Internal API for text-to-speech generation and FFmpeg media processing.

Media Tools is a supporting service for n8n workflows. Both services are deployed together through the same Docker Compose configuration.

---

## 1. Architecture

### Services

| Service | Purpose | Image / Build |
|---|---|---|
| `n8n` | Workflow automation | `docker.n8n.io/n8nio/n8n:latest` |
| `postgres` | n8n database | `postgres:16-alpine` |
| `media-tools` | TTS and FFmpeg processing | Built locally from `../media-tools` |

### Access and networking

| Component | Address | Access |
|---|---|---|
| n8n | `https://n8n.vidsikmultipurpose.com.np` | External through Cloudflare Tunnel |
| PostgreSQL | `postgres:5432` | Internal Docker network |
| Media Tools | `http://media-tools:8000` | Internal Docker network |

Network configuration:

- n8n connects to the Compose default network and the external Docker networks `proxy` and `database`.
- PostgreSQL connects to the Compose default network.
- Media Tools connects to the Compose default network.
- n8n communicates with PostgreSQL using the hostname `postgres`.
- n8n communicates with Media Tools using the hostname `media-tools`.
- PostgreSQL and Media Tools are not exposed through public ports.
- Cloudflare Tunnel provides external access to n8n through the `proxy` network.

### Architecture diagram

```text
                         Internet
                            |
                            |
                   Cloudflare Tunnel
                            |
                            |
                     Docker Network
                         proxy
                            |
                            |
                           n8n
                            |
              +-------------+-------------+
              |                           |
              |                           |
        PostgreSQL                   Media Tools
         postgres                  media-tools
          :5432                       :8000
              |                           |
              |                           |
       Persistent Data              FastAPI Application
       ./postgres-data              + Edge TTS
                                    + FFmpeg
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
└── n8n/
    ├── docker-compose.yml
    ├── .env
    ├── data/
    └── postgres-data/
```

### Persistent directories

| Directory | Purpose |
|---|---|
| `n8n/data/` | n8n application data and configuration |
| `n8n/postgres-data/` | PostgreSQL database files |
| `n8n/.env` | Actual environment variables and secrets |

The `data/` and `postgres-data/` directories are bind-mounted persistent storage. Their contents survive ordinary container replacement and `docker compose down`.

**Important:** Never commit the actual `.env`, `data/`, or `postgres-data/` directories to GitHub.

---

## 3. Prerequisites

Before deploying, ensure the following are available:

- Ubuntu Server.
- Docker Engine.
- Docker Compose.
- External Docker networks named `proxy` and `database`.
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

---

## 4. Docker Compose Configuration

File: `docker/n8n/docker-compose.yml`

This Compose file manages n8n, PostgreSQL, and Media Tools together.

```yaml
services:
  postgres:
    image: postgres:16-alpine
    restart: unless-stopped
    environment:
      - POSTGRES_USER=n8n
      - POSTGRES_PASSWORD=${POSTGRES_PASSWORD}
      - POSTGRES_DB=n8n
    volumes:
      - ./postgres-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U n8n -d n8n"]
      interval: 10s
      timeout: 5s
      retries: 10
    mem_limit: 512m

  n8n:
    image: docker.n8n.io/n8nio/n8n:latest
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
      media-tools:
        condition: service_started
    environment:
      - DB_TYPE=postgresdb
      - DB_POSTGRESDB_HOST=postgres
      - DB_POSTGRESDB_PORT=5432
      - DB_POSTGRESDB_DATABASE=n8n
      - DB_POSTGRESDB_USER=n8n
      - DB_POSTGRESDB_PASSWORD=${POSTGRES_PASSWORD}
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

**PostgreSQL**

- Uses PostgreSQL 16 Alpine.
- Database name: `n8n`.
- Database username: `n8n`.
- Stores persistent database files in `./postgres-data`.
- Uses a health check before n8n starts.
- Does not publish port `5432` on the host.

**n8n**

- Uses the official n8n Docker image.
- Connects to PostgreSQL through the internal Docker hostname `postgres`.
- Uses the persistent `./data` directory.
- Connects to the `proxy` and `database` networks.
- Uses Kathmandu timezone.
- Uses Cloudflare Tunnel for external access.

**Media Tools**

- Builds its image from the sibling `../media-tools` directory.
- Runs the FastAPI application on port `8000`.
- Shares the Compose default network with n8n.
- Does not publish port `8000` on the host.
- Does not connect to the public `proxy` network.

**Startup dependency:** `service_started` only confirms that the Media Tools container has started. It does not guarantee that its API is ready. An API health check can be added to Compose in a future improvement.

---

## 5. Environment Variables

File: `docker/n8n/.env`

The actual deployment `.env` file must contain:

```dotenv
POSTGRES_PASSWORD=your_strong_postgres_password
N8N_ENCRYPTION_KEY=your_existing_n8n_encryption_key
```

The repository should contain only `.env.example`:

```dotenv
POSTGRES_PASSWORD=replace_with_a_strong_postgres_password
N8N_ENCRYPTION_KEY=replace_with_your_existing_n8n_encryption_key
```

### Security requirements

- Never commit the actual `.env` file.
- Use a strong PostgreSQL password.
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

### 7.1 Navigate to the deployment directory

```bash
cd /home/rabikryadav/docker/n8n
```

### 7.2 Validate the Compose configuration

```bash
docker compose config --quiet
```

Resolve any configuration errors before proceeding.

### 7.3 Build and start services

```bash
docker compose up -d --build
```

Docker Compose will:

1. Start PostgreSQL.
2. Build the Media Tools image.
3. Start Media Tools.
4. Start n8n after PostgreSQL becomes healthy and Media Tools has started.

### 7.4 Check container status

```bash
docker compose ps
```

### 7.5 View logs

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
docker compose ps
```

Confirm that all three services are running and PostgreSQL is healthy.

### 8.2 Check PostgreSQL

```bash
docker compose exec postgres pg_isready -U n8n -d n8n
```

Expected result:

```text
/var/run/postgresql:5432 - accepting connections
```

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
docker compose logs --tail=100 n8n
```

Check for database connection errors or startup failures.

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
docker compose restart postgres
docker compose restart media-tools
```

### Stop services

```bash
docker compose down
```

This removes the containers and Compose-created network, but preserves the bind-mounted application and database directories.

**Do not use `docker compose down -v` as a routine shutdown command.**

### Update images and rebuild

```bash
docker compose pull
docker compose up -d --build
```

Back up important data before production updates. Review compatibility when changing application versions.

The `latest` n8n image tag can introduce new versions automatically when pulled. Consider pinning a tested version for predictable production deployments.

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

| Service | Memory limit |
|---|---:|
| PostgreSQL | 512 MB |
| n8n | 1536 MB |
| Media Tools | 768 MB |
| **Total** | **2816 MB (2.75 GiB)** |

These are maximum container memory limits, not reserved memory.

The server has 4 GB of physical RAM. Ubuntu, Docker, Cloudflare Tunnel, MySQL, and other running services also require memory.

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

A complete n8n backup should include:

1. PostgreSQL database dump.
2. n8n application data.
3. Actual `.env` file, including the original encryption key.
4. Compose configuration and Media Tools source files, maintained in GitHub.

Keep backups outside the live deployment directories and protect them from unauthorized access.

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

PostgreSQL remains running so the database can be exported.

### 11.4 Back up PostgreSQL

```bash
docker compose exec -T postgres pg_dump -U n8n -d n8n \
  > /home/rabikryadav/backups/n8n/n8n-database.sql
```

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

Check that the SQL dump is non-empty:

```bash
test -s /home/rabikryadav/backups/n8n/n8n-database.sql \
  && echo "Database dump exists and is non-empty"
```

A non-empty file does not guarantee a valid backup. Periodically test restoration in a separate environment.

**Important:** Do not simply copy a live PostgreSQL data directory as a database backup. Use PostgreSQL backup tools such as `pg_dump`.

---

## 12. Restore

The following procedure assumes a fresh deployment with an empty PostgreSQL database and an empty n8n data directory.

**Do not run this procedure against an existing installation without a verified backup and a recovery plan.**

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

The original `N8N_ENCRYPTION_KEY` must be preserved.

### 12.3 Restore n8n application data

Ensure the target `data/` directory is empty before extraction.

```bash
tar -xzf /home/rabikryadav/backups/n8n/n8n-data.tar.gz \
  -C /home/rabikryadav/docker/n8n
```

### 12.4 Start PostgreSQL

```bash
docker compose up -d postgres
```

Wait until PostgreSQL becomes healthy:

```bash
docker compose ps
```

### 12.5 Restore the database

```bash
cat /home/rabikryadav/backups/n8n/n8n-database.sql \
  | docker compose exec -T postgres psql -U n8n -d n8n
```

### 12.6 Start all services

```bash
docker compose up -d --build
```

### 12.7 Verify restoration

```bash
docker compose ps
docker compose logs --tail=100
```

Open the n8n URL and verify that workflows and stored credentials are accessible.

---

## 13. Troubleshooting

### n8n cannot connect to PostgreSQL

Check PostgreSQL status:

```bash
docker compose ps postgres
```

Check PostgreSQL logs:

```bash
docker compose logs --tail=100 postgres
```

Check database readiness:

```bash
docker compose exec postgres pg_isready -U n8n -d n8n
```

Verify the database credentials.

Changing `POSTGRES_PASSWORD` in `.env` does not automatically change the password of an existing PostgreSQL database user.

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

Do not delete persistent application directories or database volumes as a cleanup shortcut.

---

## 14. Security Checklist

- [ ] Actual `.env` is excluded from Git.
- [ ] `.env` permissions are restricted.
- [ ] Original n8n encryption key is backed up securely.
- [ ] PostgreSQL is not exposed through a host port.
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

**Repository directory:** `docker/n8n/`

**Server deployment directory:** `/home/rabikryadav/docker/n8n/`

**Related source directory:** `docker/media-tools/`

**Deployment method:** Docker Compose