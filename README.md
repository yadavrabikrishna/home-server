# Home Server

Personal home-server infrastructure running on an Acer Aspire ES1-523-DG laptop with Ubuntu Server.

This repository documents the server setup, Docker services, configuration, maintenance procedures, backups, and recovery instructions. Its purpose is to make the environment reproducible if the operating system needs to be reinstalled or the hardware is upgraded or replaced.

## Hardware

| Component | Current configuration |
|---|---|
| Device | Acer Aspire ES1-523-DG |
| Processor | AMD |
| RAM | 4 GB installed (approximately 3 GiB usable) |
| Storage | 1 TB HDD |
| Internet | Fiber connection |

Hardware upgrades, including additional RAM and an SSD, are planned but not yet documented as completed.

## Operating System and Core Software

| Component | Version / Configuration |
|---|---|
| OS | Ubuntu Server 26.04.1 LTS |
| Kernel | 7.0.0-44-generic |
| Docker Engine | 29.1.3 |
| Docker Compose | 2.40.3 |
| Timezone | Asia/Kathmandu |
| Hostname | rabi-server |
| Main server user | rabikryadav |

## Network and Remote Access

| Component | Purpose |
|---|---|
| Ethernet | Primary wired network connection |
| Wi-Fi | Secondary network connection |
| Tailscale | Private remote access |
| Cloudflare Tunnel | External access to selected services |
| `proxy` Docker network | Shared network for reverse-proxy/tunnel-connected services |
| `database` Docker network | Database connectivity |

Network configuration and routing should be reviewed before making changes. Both Ethernet and Wi-Fi currently have active connections.

## Current Services

| Service | Technology | Status |
|---|---|---|
| n8n | Docker | Running |
| n8n database | PostgreSQL 16 | Running |
| Media Tools | Custom Docker image | Running |
| MySQL | MySQL 9.7 | Running |
| phpMyAdmin | Docker | Running |
| Cloudflare Tunnel | cloudflared | Running |
| Tailscale | System service | Running |

### Service URLs

- n8n: https://n8n.vidsikmultipurpose.com.np
- phpMyAdmin: https://mysql.vidsikmultipurpose.com.np (configured as its intended URL; public routing and access protection still need verification)

## Project Goals

1. Run self-hosted applications and automation services.
2. Manage services using Docker Compose.
3. Keep configuration and deployment instructions in GitHub.
4. Keep secrets and persistent application data outside GitHub.
5. Provide reliable backup and restore procedures.
6. Make server migration and hardware upgrades straightforward.
7. Access selected services remotely using Tailscale and Cloudflare Tunnel.
8. Minimize resource consumption because the current hardware has limited RAM.

## Planned Applications

The following directories currently exist as placeholders or are planned for future deployment:

- Paperclip
- Hermes
- OpenClaw
- NemoClaw

These applications are not currently running.

## Repository Structure

The repository will gradually follow this structure:

```text
home-server/
├── README.md
├── PROJECT_STATUS.md
├── CHANGELOG.md
├── .gitignore
│
├── docs/
│   ├── architecture/
│   ├── installation/
│   ├── services/
│   ├── networking/
│   ├── backup-restore/
│   └── troubleshooting/
│
├── docker/
│   ├── n8n/
│   ├── mysql/
│   ├── cloudflared/
│   └── media-tools/
│
├── system/
│   ├── ubuntu/
│   ├── docker/
│   ├── networking/
│   └── security/
│
└── scripts/
    ├── backup/
    ├── restore/
    ├── maintenance/
    └── setup/
```

This is the proposed structure. Directories and files should be added as their configurations are documented and verified.

## Repository Rules

### Store in GitHub

- Docker Compose files
- Dockerfiles and application source code
- Installation and configuration instructions
- Sanitized configuration examples
- `.env.example` files
- Backup and restore scripts
- Troubleshooting documentation
- Architecture diagrams

### Never Commit

- `.env` files containing real secrets
- Database data directories
- Database dumps and private backups
- SSH private keys
- Cloudflare Tunnel tokens and credentials
- Tailscale authentication keys
- n8n encryption keys
- Passwords, API keys, and access tokens

Secrets must be stored securely outside the repository. Persistent data and backups must have a separate backup strategy.

## Documentation Principles

- Record actual commands used during installation.
- Mark changes as completed, pending, or planned.
- Do not document a service as verified unless it has actually been tested.
- Document configuration changes alongside the relevant service.
- Keep recovery instructions updated whenever persistent storage changes.
- Never perform destructive maintenance without a verified backup.

## Current Focus

The current focus is documenting the existing server environment and organizing Docker Compose configurations before making further infrastructure changes.