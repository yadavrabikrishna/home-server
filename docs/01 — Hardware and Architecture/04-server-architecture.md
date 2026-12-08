# Server Architecture

## 1. Overview

The home server is a repurposed Acer Aspire ES1-523 laptop running Ubuntu Server 26.04.1 LTS. Docker Compose is used to deploy and manage application services. Tailscale provides private remote administration, while Cloudflare Tunnel provides the external access path for selected web applications.

The architecture separates the host operating system, container workloads, persistent data, private administration, and public application access.

## 2. High-Level Architecture

```mermaid
flowchart TB
    Internet((Internet))
    Router["Home Router\n192.168.1.1"]
    Server["Home Server: rabi-server\nUbuntu Server 26.04.1 LTS"]
    Docker["Docker Engine"]
    Proxy["Docker network: proxy"]
    Database["Docker network: database"]
    N8N["n8n"]
    PMA["phpMyAdmin"]
    MySQL["MySQL 9.7"]
    PG["PostgreSQL 16\n(n8n database)"]
    Media["Media Tools"]
    Tunnel["cloudflared"]
    CF["Cloudflare Edge"]
    TS["Tailscale VPN"]
    Admin["Administrator device"]

    Internet --> Router
    Router --> Server
    Server --> Docker
    Docker --> Proxy
    Docker --> Database
    Proxy --> Tunnel
    Proxy --> N8N
    Proxy --> PMA
    Database --> PMA
    Database --> MySQL
    N8N --> PG
    N8N --> Media
    CF <--> Tunnel
    Admin <--> TS
    TS <--> Server
```

The diagram is a logical view of the deployment. It does not represent every Docker bridge or every firewall rule.

## 3. Host Layer

| Component | Configuration |
|---|---|
| Physical host | Acer Aspire ES1-523 |
| Hostname | `rabi-server` |
| Operating system | Ubuntu Server 26.04.1 LTS |
| Kernel | 7.0.0-44-generic |
| Timezone | `Asia/Kathmandu` |
| Container runtime | Docker Engine 29.1.3 |
| Compose | Docker Compose 2.40.3 |
| Primary network | Ethernet `192.168.1.18/24` |
| Secondary network | Wi-Fi `192.168.1.9/24` |
| Private remote access | Tailscale |

Ethernet is the preferred default route. Wi-Fi is configured as a secondary default route with metric 600. Both addresses are configured through Netplan.

## 4. Container and Application Layer

The following containers were recorded as running in the project status on 2026-12-08.

| Container | Image / build | Role |
|---|---|---|
| `n8n-n8n-1` | `docker.n8n.io/n8nio/n8n:latest` | Workflow automation |
| `n8n-postgres-1` | `postgres:16-alpine` | n8n database |
| `n8n-media-tools-1` | `n8n-media-tools` | Media processing support |
| `mysql-server` | `mysql:9.7` | MySQL database service |
| `phpmyadmin` | `phpmyadmin:latest` | MySQL administration interface |
| `cloudflared-cloudflared-1` | `cloudflare/cloudflared:latest` | Cloudflare Tunnel connector |

Container names are the names observed in Docker, not necessarily the Compose service keys.

### 4.1 n8n stack

The n8n Compose project runs n8n with PostgreSQL and the media-tools container.

- n8n connects to PostgreSQL over the Compose network.
- PostgreSQL data is persisted on the host.
- n8n application data is persisted on the host.
- n8n and cloudflared are connected to the shared `proxy` network for the configured external access path.
- Media Tools is built from the local `~/docker/media-tools` build context.

Recorded persistent paths:

| Data | Host path |
|---|---|
| n8n application data | `~/docker/n8n/data` |
| PostgreSQL data | `~/docker/n8n/postgres-data` |
| Media Tools source/build context | `~/docker/media-tools` |

### 4.2 MySQL and phpMyAdmin

MySQL and phpMyAdmin are deployed in a separate Compose project.

- MySQL uses the `database` Docker network.
- phpMyAdmin is connected to both `database` and `proxy`.
- MySQL is not intended to be exposed directly on the public internet.
- phpMyAdmin is the web-based management interface; access must remain protected by the configured access controls.

Recorded MySQL data path: `~/docker/mysql/data`.

### 4.3 Cloudflare Tunnel

The `cloudflared` container is connected to the Docker `proxy` network. Cloudflare Tunnel provides an outbound-initiated connection from the home server to Cloudflare, allowing configured hostnames to reach selected internal services without directly publishing their container ports on the home router.

The exact hostname-to-service rules, origin URLs, and Access policies must be maintained in the Cloudflare configuration and verified against the live dashboard/configuration. Do not infer those values from the presence of the container alone.

## 5. Docker Network Design

| Network | Intended role | Connected services recorded |
|---|---|---|
| `proxy` | Shared path for tunnel-connected web applications | cloudflared, n8n, phpMyAdmin |
| `database` | Database connectivity | MySQL, phpMyAdmin |
| `n8n_default` | Internal n8n Compose communication | n8n, PostgreSQL, Media Tools (as configured by Compose) |
| `bridge` | Docker default bridge | Default network |
| `host` | Host network mode | No application mapping documented |
| `none` | Disabled networking | No application mapping documented |

The `database` network was previously reported as an internal Docker network. Confirm its current `Internal` property before relying on this document as a firewall/security assertion.

## 6. Remote Access Paths

### Private administration

Tailscale provides private access to the server. The server's recorded Tailscale IPv4 address is `100.92.142.115`. SSH administration is performed over the Tailscale network.

### Public web applications

Cloudflare Tunnel is used for selected web applications. The documented n8n hostname is:

- `https://n8n.vidsikmultipurpose.com.np`

The phpMyAdmin hostname is intended to be:

- `https://mysql.vidsikmultipurpose.com.np`

The phpMyAdmin hostname and its Cloudflare Access policy should be rechecked before treating public access as verified.

## 7. Persistent Data and Secrets

Persistent application data is stored on the server outside the Git repository. The repository should contain deployment definitions, sanitized examples, scripts, and documentation—not live data or credentials.

Never commit:

- Real `.env` files
- n8n encryption keys
- Database passwords or dumps
- Cloudflare Tunnel credentials or tokens
- Tailscale authentication keys
- SSH private keys
- Application data directories

Backups must be maintained separately from GitHub. Before migrations, upgrades, or storage changes, verify that a restorable backup exists.

## 8. Resource Constraints

The current host has 4 GB installed RAM (approximately 3 GiB usable) and a mechanical 1 TB HDD. The CPU is an AMD E1-7010 with 2 cores and 2 threads.

These constraints affect how many services can run concurrently. Monitor memory, swap, CPU load, disk I/O, and temperature before deploying additional applications. RAM and SSD upgrades are planned, not yet recorded as completed.

## 9. Verification and Maintenance

After changing a Compose project or network:

1. Review the Compose configuration before applying it.
2. Confirm persistent bind mounts and named volumes.
3. Confirm that secrets are supplied outside Git.
4. Apply changes to one stack at a time.
5. Check container health and logs.
6. Test application access through its intended private or public route.
7. Update this document when the actual topology changes.

Useful inspection commands:

```bash
# Show running containers
docker ps

# Show Docker networks
docker network ls

# Inspect a network and its connected containers
docker network inspect proxy
docker network inspect database
docker network inspect n8n_default

# Show Compose projects
docker compose ls

# Show host addresses and routes
ip -4 -br addr
ip route
```

Do not paste command output containing passwords, tokens, or other secrets into public issues or documentation.

## 10. Related Documents

- [Hardware Specifications](./01-hardware-specifications.md)
- [RAM and Storage Configuration](./02-ram-and-storage.md)
- [Network and Internet Setup](./03-network-and-internet.md)
- [Domain and Subdomain Mapping](./05-domain-and-subdomain-mapping.md)
