# 01 — Hardware and Architecture

This section documents the physical hardware, storage configuration, network infrastructure, server architecture, and domain mapping of the home server.

The purpose is to maintain an accurate technical record of the infrastructure and make future hardware upgrades, operating-system reinstallations, and server migrations easier.

## Documentation

1. [Hardware Specifications](./01-hardware-specifications.md)
2. [RAM and Storage Configuration](./02-ram-and-storage.md)
3. [Network and Internet Setup](./03-network-and-internet.md)
4. [Server Architecture](./04-server-architecture.md)
5. [Domain and Subdomain Mapping](./05-domain-and-subdomain-mapping.md)

## Current Hardware

- Device: Acer Aspire ES1-523-DG
- Processor: AMD
- Installed RAM: 4 GB
- Storage: 1 TB HDD

Detailed hardware information will be recorded after verifying the system specifications.

## Current Infrastructure

- Operating System: Ubuntu Server 26.04.1 LTS
- Hostname: `rabi-server`
- Container Platform: Docker Engine
- Container Management: Docker Compose
- Remote Access: Tailscale
- External Service Access: Cloudflare Tunnel

## Documentation Policy

- Record actual hardware and configuration details.
- Distinguish verified information from assumptions.
- Update documentation after hardware or network changes.
- Never include passwords, private keys, API tokens, or other credentials.
- Keep architecture diagrams synchronized with the actual deployment.