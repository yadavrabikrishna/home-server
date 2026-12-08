# Project Status

**Project:** Home Server
**Last Updated:** 2026-12-08
**Hostname:** `rabi-server`

## 1. Server Overview

| Item             | Current Status             |
| ---------------- | -------------------------- |
| Hardware         | Acer Aspire ES1-523-DG     |
| Operating System | Ubuntu Server 26.04.1 LTS  |
| Kernel           | 7.0.0-44-generic           |
| Docker Engine    | 29.1.3                     |
| Docker Compose   | 2.40.3                     |
| RAM              | Approximately 3 GiB usable |
| Storage          | 1 TB HDD                   |
| Timezone         | Asia/Kathmandu             |

## 2. Installed Infrastructure

| Component                 | Status    | Notes                                    |
| ------------------------- | --------- | ---------------------------------------- |
| Ubuntu Server             | Completed | Installed and running                    |
| Docker Engine             | Completed | Version 29.1.3                           |
| Docker Compose            | Completed | Version 2.40.3                           |
| Tailscale                 | Running   | Remote access service enabled            |
| Cloudflare Tunnel         | Running   | Container connected to proxy network     |
| Docker `proxy` network    | Created   | Shared network                           |
| Docker `database` network | Created   | Internal status still needs verification |
| Ethernet                  | Connected | 192.168.1.18                             |
| Wi-Fi                     | Connected | 192.168.1.9                              |

## 3. Running Docker Containers

| Container                   | Image                            | Status              |
| --------------------------- | -------------------------------- | ------------------- |
| `phpmyadmin`                | `phpmyadmin:latest`              | Running             |
| `mysql-server`              | `mysql:9.7`                      | Running and healthy |
| `n8n-n8n-1`                 | `docker.n8n.io/n8nio/n8n:latest` | Running             |
| `n8n-postgres-1`            | `postgres:16-alpine`             | Running and healthy |
| `n8n-media-tools-1`         | `n8n-media-tools`                | Running             |
| `cloudflared-cloudflared-1` | `cloudflare/cloudflared:latest`  | Running             |

## 4. Current Application Configuration

### n8n

- Version: 3.4.5
- Deployment: Docker Compose
- Database: PostgreSQL 16
- Database name: `n8n`
- Database user: `n8n`
- Public URL: `https://n8n.vidsikmultipurpose.com.np`
- Timezone: Asia/Kathmandu
- Persistent application data: `~/docker/n8n/data`
- PostgreSQL data: `~/docker/n8n/postgres-data`
- Media Tools: Custom container built from `~/docker/media-tools`

### MySQL

- Image: `mysql:9.7`
- Container: `mysql-server`
- Status: Running and healthy
- Persistent data: `~/docker/mysql/data`
- Management interface: phpMyAdmin
- Shared Docker network: `database`

### phpMyAdmin

- Image: `phpmyadmin:latest`
- Container: `phpmyadmin`
- Connected networks: `database` and `proxy`
- Intended URL: `https://mysql.vidsikmultipurpose.com.np`
- Cloudflare Access and public routing: Not yet verified

### PostgreSQL

- Version: 16.16
- Currently deployed inside the n8n Compose project.
- Not yet separated into an independent Compose project.
- Current database is used by n8n.

## 5. Persistent Data Locations

| Service        | Host Directory               |
| -------------- | ---------------------------- |
| n8n            | `~/docker/n8n/data`          |
| n8n PostgreSQL | `~/docker/n8n/postgres-data` |
| MySQL          | `~/docker/mysql/data`        |
| Media Tools    | `~/docker/media-tools`       |

**Important:** These directories contain persistent data or application source. Do not delete or recreate them without verified backups.

## 6. Docker Networks

| Network       | Purpose                          |
| ------------- | -------------------------------- |
| `bridge`      | Default Docker network           |
| `host`        | Host networking                  |
| `none`        | Disabled networking              |
| `database`    | Database connectivity            |
| `proxy`       | Shared proxy/tunnel connectivity |
| `n8n_default` | n8n Compose project network      |

The `database` network's internal configuration still needs inspection.

## 7. Planned Work

### High Priority

- [x] Create and initialize the private GitHub repository.
- [x] Add `.gitignore` before committing server configuration.
- [x] Document existing Docker Compose configurations.
- [x] Verify the `database` network's internal setting.
- [ ] Document backup and restore procedures.
- [x] Verify Cloudflare Tunnel routes and Access protection.
- [x] Verify phpMyAdmin remote access security.

### Database Architecture

- [ ] Preserve the existing n8n PostgreSQL data during any migration.
- [ ] Configure separate databases and users for future applications.
- [ ] Retain MySQL while existing dependencies are being evaluated.

### Hardware

- [ ] Consider upgrading RAM.
- [ ] Consider replacing the HDD with an SSD.
- [ ] Document hardware changes and any required system adjustments.

### Future Applications

- [ ] Paperclip
- [ ] Hermes
- [ ] OpenClaw
- [ ] NemoClaw

These are planned only; none is currently deployed.

## 8. Important Operational Rules

1. Never delete persistent data directories during routine cleanup.
2. Never expose database ports directly to the public internet.
3. Do not commit real `.env` files or credentials.
4. Keep database backups separate from GitHub.
5. Verify backups before performing migrations.
6. Do not change PostgreSQL major versions as part of a simple Compose relocation.
7. Verify services after every infrastructure change.

## 9. Status Legend

- **Completed:** Configuration or installation has been performed.
- **Running:** Service is currently running.
- **Pending:** Work has not yet been completed.
- **Planned:** Future work, not yet started.
- **Needs verification:** Configuration exists, but its behavior has not been confirmed.