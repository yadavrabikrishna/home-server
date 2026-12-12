# Shared PostgreSQL

One standalone PostgreSQL 16 container that serves every application on the home server. Each application gets its own database and its own user, so apps cannot read each other's data. The server is reachable only from other Docker containers on the `database` network. It is not published on any host port.

First application using it: **n8n**. Applications added later follow [Adding a new application](#adding-a-new-application).

Suggested location in this repository: `docker/postgres/README.md`.

## Status

| Item | Status | Notes |
| ---- | ------ | ----- |
| Postgres container | Running, verified | `docker compose ps` shows `healthy` |
| `n8n` database and user | Created, verified | Listed by `\l` inside the container |
| n8n switched to shared Postgres | Running, verified except the `media-tools` call | Migrations completed, editor accessible, owner account created, n8n tables present in the `n8n` database. The `media-tools` test call is still to be checked (see [verification checklist](#verification-checklist)) |
| Backup and restore commands | **Not yet tested** | Run one full backup and one test restore before relying on them |

## Layout

Server path: `/home/rabikryadav/docker/postgres`

```
postgres/
├── docker-compose.yml
├── .env                 # real secrets, never committed
├── .env.example         # committed, empty values
├── README.md
└── data/                # database files, created on first start, never committed
```

## Configuration

### `docker-compose.yml`

```yaml
services:
  postgres:
    image: postgres:16-alpine
    container_name: postgres
    restart: unless-stopped
    environment:
      - POSTGRES_USER=pgadmin
      - POSTGRES_PASSWORD=${POSTGRES_ADMIN_PASSWORD}
      - POSTGRES_DB=postgres
    command: ["postgres", "-c", "max_connections=50", "-c", "shared_buffers=128MB"]
    volumes:
      - ./data:/var/lib/postgresql/data
    networks: [database]
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U pgadmin -d postgres"]
      interval: 10s
      timeout: 5s
      retries: 10
    mem_limit: 512m

networks:
  database:
    external: true
```

Key points:

- `container_name: postgres` makes the hostname `postgres` resolve for every container on the `database` network.
- No `ports:` section, so nothing is exposed on the host.
- `max_connections=50`, `shared_buffers=128MB` and `mem_limit: 512m` keep memory use low for the 4 GB server. Revisit after the RAM upgrade.
- `pgadmin` is the superuser. Applications never use it.

### `.env.example`

```
POSTGRES_ADMIN_PASSWORD=
N8N_DB_PASSWORD=
```

## Prerequisites

The external Docker networks `database` and `proxy` must exist:

```bash
docker network ls | grep -E 'database|proxy'
```

If `database` is missing:

```bash
docker network create database
```

## Installation

Commands used on the server:

```bash
mkdir -p /home/rabikryadav/docker/postgres
cd /home/rabikryadav/docker/postgres
```

Create `docker-compose.yml` with the content above, then generate the passwords. Hex passwords avoid special-character problems in connection settings:

```bash
cat > .env <<EOF
POSTGRES_ADMIN_PASSWORD=$(openssl rand -hex 24)
N8N_DB_PASSWORD=$(openssl rand -hex 24)
EOF
chmod 600 .env
```

Start and check:

```bash
docker compose up -d
sleep 10
docker compose ps
```

Expected: status `Up ... (healthy)` and port `5432/tcp` (container-only, not mapped to the host).

Create the n8n database and user:

```bash
cd /home/rabikryadav/docker/postgres
set -a; source .env; set +a
docker exec -i postgres psql -U pgadmin -d postgres -v ON_ERROR_STOP=1 -v p="$N8N_DB_PASSWORD" <<'SQL'
CREATE ROLE n8n LOGIN PASSWORD :'p';
CREATE DATABASE n8n OWNER n8n;
REVOKE ALL ON DATABASE n8n FROM PUBLIC;
SQL
docker exec postgres psql -U pgadmin -d postgres -c '\l'
```

Expected: `CREATE ROLE`, `CREATE DATABASE`, `REVOKE`, and a database list that includes `n8n` owned by `n8n`.

## n8n changes

n8n used to run its own PostgreSQL container inside its own compose project. That container is removed. n8n now connects to the shared one.

What changed in `docker/n8n/`:

- The `postgres` service was removed from `docker-compose.yml`.
- `depends_on` no longer lists Postgres (see the note below).
- `DB_POSTGRESDB_PASSWORD` now reads `${N8N_DB_PASSWORD}` instead of `${POSTGRES_PASSWORD}`.
- `.env`: `POSTGRES_PASSWORD` was removed and `N8N_DB_PASSWORD` was added (same value as in `docker/postgres/.env`). `N8N_ENCRYPTION_KEY` is unchanged.
- The old `postgres-data/` folder is no longer used.

### `docker/n8n/docker-compose.yml`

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
    networks: [default, proxy, database]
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

Networks: `default` lets n8n reach `media-tools`, `proxy` lets Cloudflare Tunnel reach n8n, and `database` lets n8n reach Postgres.

### `docker/n8n/.env.example`

```
N8N_ENCRYPTION_KEY=
N8N_DB_PASSWORD=
```

### Data folder permissions

n8n runs inside its container as user `node` (UID 1000). The bind-mounted `./data` folder must be owned by that user. If Docker creates `./data` by itself on first start, it is owned by root and n8n crashes in a loop with `EACCES: permission denied, open '/home/node/.n8n/config'`. Create and fix the folder before the first start, or fix it afterwards and restart:

```bash
cd /home/rabikryadav/docker/n8n
docker compose stop n8n
mkdir -p data
chown -R 1000:1000 data
docker compose up -d
```

### Start order

Docker Compose cannot make one project wait for another. If Postgres is not ready when n8n starts, n8n fails to connect and `restart: unless-stopped` retries until Postgres is up. After a reboot this settles by itself within a minute or two. To start manually, bring up Postgres first:

```bash
cd /home/rabikryadav/docker/postgres && docker compose up -d
cd /home/rabikryadav/docker/n8n && docker compose up -d
```

## Verification checklist

Complete these and then update the [Status](#status) table.

```bash
cd /home/rabikryadav/docker/n8n
docker compose ps
docker compose logs --tail 60 n8n
docker exec postgres psql -U pgadmin -d n8n -c '\dt'
```

- [x] n8n container is `Up` and not restarting
- [x] n8n logs show the database migrations completing and the editor becoming accessible, with no connection errors
- [x] `\dt` lists tables created by n8n inside the `n8n` database
- [x] `https://n8n.vidsikmultipurpose.com.np` loads and an owner account can be created
- [ ] A test workflow with an HTTP Request node to `http://media-tools:8000/health` returns `{"ok": true}`

## Daily operations

```bash
cd /home/rabikryadav/docker/postgres

docker compose ps                                          # status
docker compose logs --tail 50 postgres                     # logs
docker exec -it postgres psql -U pgadmin -d postgres       # admin shell
docker exec postgres psql -U pgadmin -d postgres -c '\l'   # list databases
docker exec postgres psql -U pgadmin -d postgres -c '\du'  # list users
docker compose restart postgres                            # restart
```

### Updating

Minor updates within PostgreSQL 16:

```bash
docker compose pull
docker compose up -d
```

A **major** version change (for example 16 to 17) cannot be done by editing the image tag. Take a backup, create a new data directory, and restore into it.

## Backup and restore

Status: **not yet tested**. Run a backup and a test restore (into a throwaway database) before relying on these.

Keep backups outside this repository, for example in `/home/rabikryadav/backups/postgres/`.

### Back up

```bash
mkdir -p /home/rabikryadav/backups/postgres
cd /home/rabikryadav/backups/postgres

# one database (compressed custom format)
docker exec postgres pg_dump -U pgadmin -Fc n8n > n8n-$(date +%F).dump

# users and their password hashes
docker exec postgres pg_dumpall -U pgadmin --globals-only > globals-$(date +%F).sql

chmod 600 *.dump *.sql
```

Back up the n8n encryption key (`N8N_ENCRYPTION_KEY` in `docker/n8n/.env`) separately and securely. Credentials stored in the n8n database cannot be decrypted without it.

### Restore one database

Stop the application first, then restore into an empty database owned by the application user:

```bash
cd /home/rabikryadav/docker/n8n && docker compose stop n8n

docker exec -i postgres pg_restore -U pgadmin -d n8n --clean --if-exists --no-owner --role=n8n < /home/rabikryadav/backups/postgres/n8n-YYYY-MM-DD.dump

docker compose start n8n
```

Replace `YYYY-MM-DD` with the real file date.

## Adding a new application

Every application gets its own user and database. Use letters, digits and underscores only in the application name.

```bash
cd /home/rabikryadav/docker/postgres

APP=myapp
APP_PASS=$(openssl rand -hex 24)
echo "${APP^^}_DB_PASSWORD=$APP_PASS" >> .env

docker exec -i postgres psql -U pgadmin -d postgres -v ON_ERROR_STOP=1 -v u="$APP" -v p="$APP_PASS" <<'SQL'
CREATE ROLE :"u" LOGIN PASSWORD :'p';
CREATE DATABASE :"u" OWNER :"u";
REVOKE ALL ON DATABASE :"u" FROM PUBLIC;
SQL

docker exec postgres psql -U pgadmin -d postgres -c '\l'
```

Then in the application's own compose project:

- join the external `database` network
- host `postgres`, port `5432`
- database and user: the application name
- password: copy the value from `docker/postgres/.env` into the application's own `.env`
- add the new key to `.env.example` in this folder

This exact variable-based form was not run on the server yet. The fixed-name form used for n8n above was.

## Security notes

- No host port is published. Remote administration goes through Tailscale and `docker exec` on the server. Do not route PostgreSQL through Cloudflare Tunnel.
- `.env` files are `chmod 600`. Never commit them.
- Each application user can only connect to its own database (`REVOKE ALL ... FROM PUBLIC`).
- Only the admin shell uses `pgadmin`. Applications never do.
- While the create-user command runs, the password is briefly visible in the host process list. This is acceptable on a single-user server.
- Use `docker compose config -q` to validate a compose file. Plain `docker compose config` prints secret values.

## Troubleshooting

| Symptom | Check |
| ------- | ----- |
| Postgres container not `healthy` | `docker compose logs --tail 50 postgres` |
| `network database not found` | `docker network create database` |
| n8n log: connection refused or host not found | Postgres running and healthy? n8n has `database` in its `networks`? Host is exactly `postgres`? |
| n8n log: password authentication failed | `N8N_DB_PASSWORD` in `docker/n8n/.env` must match the value used when the role was created. See below |
| Postgres: `permission denied` on `data/` | Do not change ownership of `postgres/data/`. The Postgres container manages it |
| n8n: `EACCES: permission denied, open '/home/node/.n8n/config'` | `n8n/data/` must be owned by UID 1000. See [Data folder permissions](#data-folder-permissions) |

Passwords in `.env` are applied only when a role is created. Changing the value later does not change the password inside PostgreSQL. To change it:

```bash
cd /home/rabikryadav/docker/postgres
set -a; source .env; set +a
docker exec -i postgres psql -U pgadmin -d postgres -v ON_ERROR_STOP=1 -v p="$N8N_DB_PASSWORD" <<'SQL'
ALTER ROLE n8n PASSWORD :'p';
SQL
```

Then restart the application. The same applies to `POSTGRES_ADMIN_PASSWORD` once `data/` exists.

## Repository rules for this folder

Commit:

- `docker-compose.yml`
- `.env.example`
- this `README.md`

Never commit:

- `.env`
- `data/`
- `*.dump`, `*.sql` and other backups
- `*.bak` files

Suggested `.gitignore` lines:

```
.env
data/
postgres-data/
*.dump
*.sql
*.bak
```

## Change history

- 2026-12-12: Standalone PostgreSQL 16 created. n8n moved from its own bundled Postgres to the shared one. MySQL and phpMyAdmin unchanged.
