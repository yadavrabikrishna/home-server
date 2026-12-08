# Changelog

All notable changes to this home-server project will be documented in this file.

The format follows a simplified Keep a Changelog structure.

## [Unreleased]

### Planned

- Organize server configuration into a private GitHub repository.
- Document Ubuntu Server installation and initial configuration.
- Document Docker Engine and Docker Compose installation.
- Add reproducible deployment instructions for existing services.
- Create backup and restore procedures.
- Evaluate separating PostgreSQL from the n8n Compose project.
- Evaluate future self-hosted applications: Paperclip, Hermes, OpenClaw, and NemoClaw.
- Document future RAM and SSD upgrades.

### Current Infrastructure

- Ubuntu Server 26.04.1 LTS.
- Docker Engine 29.1.3.
- Docker Compose 2.40.3.
- n8n with PostgreSQL 16.
- MySQL 9.7 with phpMyAdmin.
- Custom n8n Media Tools container.
- Cloudflare Tunnel.
- Tailscale.

## [2026-12-08] - Initial Documentation

### Documented

- Current server hardware and operating system.
- Docker Engine and Docker Compose versions.
- Running containers and their images.
- Existing Docker networks.
- n8n and PostgreSQL deployment arrangement.
- MySQL and phpMyAdmin deployment arrangement.
- Persistent data directory locations.
- Existing domain and service URL configuration.
- Future infrastructure plans.

### Decisions

- Use GitHub as the source of truth for server configuration and deployment instructions.
- Keep secrets and persistent application data outside GitHub.
- Use Docker Compose to manage self-hosted applications.
- Maintain separate databases and database users for individual applications where supported.
- Preserve existing persistent data during future infrastructure migrations.
- Document verified configurations rather than assumed configurations.

### Pending Verification

- Cloudflare Tunnel public hostname routing.
- Cloudflare Access protection for phpMyAdmin.
- Whether the Docker `database` network is configured as internal.
- Backup and restore procedures.

---

## Changelog Guidelines

Use these categories when recording future changes:

- **Added:** New services, scripts, documentation, or infrastructure.
- **Changed:** Existing configuration or behavior modified.
- **Fixed:** Configuration or service issues resolved.
- **Removed:** Services, packages, containers, or configurations removed.
- **Security:** Security-related improvements or changes.
- **Backup:** Backup and recovery procedure changes.

Record the date of each meaningful infrastructure change. Do not record a planned action as completed until it has actually been performed and verified.