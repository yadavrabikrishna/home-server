# Docker Environment

**Host:** `rabi-server`  
**Operating system:** Ubuntu Server 26.04.1 LTS  
**Main Docker directory:** `/home/rabikryadav/docker`  
**Management method:** Docker Compose

This guide records the current Docker environment and provides a reproducible baseline for rebuilding it. It separates observed settings from recommended setup steps. Commands are written as complete, copyable shell blocks; read the notes before running commands that change the host.

> **Important:** Docker Engine and Compose are already installed on this server. The exact historical installation method is not recorded. Do not rerun the installation procedure on the live host just to match this document. The installation commands below are for a fresh/rebuilt Ubuntu host.

## 1. Purpose

Docker provides the container runtime for the server's self-hosted applications. Docker Compose defines and operates each application stack. Keeping each service in its own directory makes deployments easier to inspect, update, back up, and restore.

The repository stores sanitized Compose files, examples, scripts, and documentation. Live secrets and persistent application data remain on the server and must not be committed to GitHub.

## 2. Current Environment

| Component | Recorded state |
|---|---|
| Ubuntu | 26.04.1 LTS, 64-bit |
| Docker Engine | 29.1.3 |
| Docker Compose plugin | 2.40.3 |
| Docker data root | Default location unless live inspection confirms otherwise |
| Compose project directory | `~/docker/` |
| Host RAM | 4 GB installed; approximately 3 GiB usable |
| CPU | AMD E1-7010, 2 cores / 2 threads |
| Storage | 1 TB rotational HDD |
| Container management | Docker Compose |

The Docker package source and any custom daemon settings have not been captured. Verify them on the live host before assuming the defaults.

### Verify installed versions and service state

Run on the server:

~~~bash
docker --version
docker compose version
docker version
sudo systemctl status docker --no-pager
sudo systemctl is-enabled docker
sudo docker info
~~~

To inspect the daemon's configured data root and resource information:

~~~bash
docker info --format 'DockerRootDir={{.DockerRootDir}}'
docker info --format 'CPUs={{.NCPU}} Memory={{.MemTotal}}'
~~~

## 3. Prerequisites

For a fresh installation:

- Ubuntu Server 26.04 LTS, 64-bit, on a supported architecture.
- A user with `sudo` access.
- Internet connectivity for package and image downloads.
- Host firewall and SSH access planned before changing networking.
- A separate location for application secrets and persistent data backups.

For this existing server, the following components are already recorded as present:

- Docker Engine and Docker Compose.
- Docker networks named `proxy` and `database`.
- Docker Compose project directories under `~/docker`.
- Tailscale and Cloudflare Tunnel; see [Remote Access and Networking](../04%20%E2%80%94%20Remote%20Access%20and%20Networking/README.md).

## 4. Docker Engine and Compose Installation

### 4.1 Installation status

Docker Engine 29.1.3 and Docker Compose 2.40.3 are recorded as installed. The original package source and installation commands were not retained.

For a rebuild, use Docker's official Ubuntu APT repository. Docker's current Ubuntu documentation lists Ubuntu 26.04 LTS as supported and installs Compose as the `docker-compose-plugin` package.

Official reference: [Install Docker Engine on Ubuntu](https://docs.docker.com/engine/install/ubuntu/).

### 4.2 Install from Docker's official APT repository

**Fresh host / rebuild only.** First inspect the operating system and architecture:

~~~bash
cat /etc/os-release
dpkg --print-architecture
~~~

Remove conflicting distribution packages only after confirming they are installed and that this is a fresh host with no workloads or data to preserve. Do not purge packages or remove Docker data directories on the current server.

On a fresh host, configure Docker's official repository:

~~~bash
sudo apt update
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

sudo tee /etc/apt/sources.list.d/docker.sources > /dev/null <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Architectures: $(dpkg --print-architecture)
Signed-By: /etc/apt/keyrings/docker.asc
EOF

sudo apt update
~~~

Install Engine, CLI, containerd, Buildx, and the Compose plugin:

~~~bash
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
~~~

Enable and start Docker:

~~~bash
sudo systemctl enable --now docker
sudo systemctl status docker --no-pager
~~~

Verify the installation:

~~~bash
sudo docker run --rm hello-world
docker --version
docker compose version
~~~

The `hello-world` test downloads a small image and runs a one-shot container. It does not deploy an application stack.

### 4.3 Running Docker without sudo

By default, use `sudo docker ...` if the account is not configured for Docker group access.

Adding a user to the `docker` group grants privileges effectively equivalent to root. Only do this if that security trade-off is understood and intended.

Optional configuration for the current login user:

~~~bash
sudo usermod -aG docker "$USER"
~~~

Then sign out completely and sign in again. Verify:

~~~bash
id
docker ps
~~~

Do not add service accounts or other users to the Docker group without an explicit access requirement. This server's confirmed Docker-group membership has not been recorded.

## 5. Directory Structure

The server uses `~/docker` as the parent directory for Compose projects and supporting build contexts.

Recorded or planned directories:

~~~text
/home/rabikryadav/docker/
├── cloudflared/
├── media-tools/
├── mysql/
│   ├── data/                 # Persistent MySQL data; never commit
│   ├── .env                  # Live secrets; never commit
│   └── docker-compose.yml
├── n8n/
│   ├── data/                 # Persistent n8n data; never commit
│   ├── postgres-data/        # Persistent PostgreSQL data; never commit
│   ├── .env                  # Live secrets; never commit
│   └── docker-compose.yml
├── hermes/                   # Placeholder / planned
├── nemoclaw/                 # Placeholder / planned
├── openclaw/                 # Placeholder / planned
└── paperclip/                # Placeholder / planned
~~~

This is a logical inventory, not a guarantee that every file shown exists. Check the live filesystem before editing or restoring a project.

Inspect the current directories:

~~~bash
find "$HOME/docker" -maxdepth 2 -type d -print | sort
find "$HOME/docker" -maxdepth 2 -type f -printf '%p\n' | sort
~~~

Create the parent and project directories on a fresh host:

~~~bash
mkdir -p "$HOME/docker"/{cloudflared,media-tools,mysql,n8n,hermes,nemoclaw,openclaw,paperclip}
chmod 700 "$HOME/docker"
~~~

Create service-specific data directories only when the corresponding Compose configuration requires them. Example for the current MySQL and n8n bind-mount layout:

~~~bash
mkdir -p "$HOME/docker/mysql/data"
mkdir -p "$HOME/docker/n8n/data"
mkdir -p "$HOME/docker/n8n/postgres-data"
~~~

Do not run recursive ownership or permission changes against existing data directories without checking the container UID/GID and current ownership first.

### Directory rules

- One Compose project per service or logically related stack.
- Keep the Compose file and sanitized `.env.example` beside the project documentation/configuration.
- Keep actual `.env` files on the server only, with restrictive permissions.
- Keep database and application data in persistent bind mounts or named volumes.
- Keep backups outside the live data directory and preferably on separate storage.
- Never use `docker compose down -v` as a routine stop/restart command.

## 6. Docker Networks

### 6.1 Current network inventory

| Network | Recorded purpose |
|---|---|
| `proxy` | Shared network for Cloudflare Tunnel and selected web applications |
| `database` | Database connectivity for MySQL and phpMyAdmin |
| `n8n_default` | Internal n8n Compose project network |
| `bridge` | Docker default bridge |
| `host` | Host network mode |
| `none` | No container networking |

Recorded attachments include cloudflared, n8n, and phpMyAdmin on `proxy`; MySQL and phpMyAdmin on `database`; and the n8n stack on `n8n_default`. Confirm current attachments before changing them.

### 6.2 Inspect networks

~~~bash
docker network ls
docker network inspect proxy
docker network inspect database
docker network inspect n8n_default
~~~

Show only useful network details:

~~~bash
docker network inspect proxy --format 'Name={{.Name}} Driver={{.Driver}} Internal={{.Internal}}'
docker network inspect database --format 'Name={{.Name}} Driver={{.Driver}} Internal={{.Internal}}'
docker network inspect n8n_default --format 'Name={{.Name}} Driver={{.Driver}} Internal={{.Internal}}'
~~~

The `database` network's `Internal` property must be checked against the live output before describing it as isolated from external networks.

### 6.3 Create shared networks on a rebuild

Create the shared networks only if they do not already exist. These commands are safe to repeat because the check prevents duplicate creation:

~~~bash
docker network inspect proxy >/dev/null 2>&1 || docker network create proxy
docker network inspect database >/dev/null 2>&1 || docker network create database
~~~

Do not set `--internal` on an existing network or recreate a network without first checking which containers use it and how their Compose files refer to it. Network recreation can interrupt service connectivity.

The `n8n_default` network is normally managed by the n8n Compose project. Let Compose create it rather than manually creating a network with a potentially conflicting name.

### 6.4 Network design rules

- Attach a container only to networks it needs.
- Use Compose service names for container-to-container communication.
- Do not publish database ports to the host merely to allow another container to reach a database.
- Keep public ingress limited to services intentionally routed through Cloudflare Tunnel.
- A Docker network is not an authentication boundary.
- Review every `ports:` entry in Compose files; a container attached to a private network can still have a host port published.
- Docker-published ports may bypass expected UFW filtering. Review Docker's firewall guidance before relying on UFW to restrict container traffic.

## 7. Container and Compose Management Commands

Run commands from the relevant Compose project directory unless a command explicitly uses a container name or network.

### 7.1 General Docker status

~~~bash
docker ps
docker ps -a
docker images
docker volume ls
docker network ls
docker system df
docker compose ls
~~~

### 7.2 Inspect a container

~~~bash
docker inspect CONTAINER_NAME
docker logs --tail 100 CONTAINER_NAME
docker logs --since 1h CONTAINER_NAME
docker stats --no-stream
~~~

Replace `CONTAINER_NAME` with an actual name from `docker ps -a`. Do not paste unredacted inspect output into public documentation; environment variables may contain secrets.

### 7.3 Compose project commands

Change to a project directory first. Example for n8n:

~~~bash
cd "$HOME/docker/n8n"
~~~

Validate the Compose file and resolve its configuration:

~~~bash
docker compose config --quiet
~~~

To inspect the rendered configuration, use caution: resolved environment values may include secrets.

~~~bash
docker compose config
~~~

Start or apply a project:

~~~bash
docker compose up -d
~~~

List services and status:

~~~bash
docker compose ps
docker compose ps -a
~~~

View logs:

~~~bash
docker compose logs --tail 100
docker compose logs -f
~~~

Restart or stop a project:

~~~bash
docker compose restart
docker compose stop
~~~

Start a stopped project:

~~~bash
docker compose start
~~~

Pull images and apply updates:

~~~bash
docker compose pull
docker compose up -d
~~~

Recreate containers after a configuration change:

~~~bash
docker compose up -d --force-recreate
~~~

Use `--force-recreate` only when a recreation is intended. Review persistent mounts and service impact first.

Stop and remove project containers and networks while preserving named volumes:

~~~bash
docker compose down
~~~

**Do not append `-v`** unless you intentionally plan to delete Compose-managed named volumes and have verified backups. Bind-mounted host directories are not removed by `down`, but they still require separate protection.

### 7.4 Useful host-level checks

~~~bash
sudo systemctl status docker --no-pager
sudo journalctl -u docker -n 100 --no-pager
sudo journalctl -u containerd -n 100 --no-pager
sudo ss -lntup
df -hT
free -h
uptime
~~~

## 8. Resource Limits and Monitoring

### 8.1 Hardware constraints

The current server has approximately 3 GiB usable RAM, a 2-core / 2-thread CPU, and a mechanical HDD. Multiple database and automation containers can compete for memory, CPU, and disk I/O.

Do not assign arbitrary hard limits to existing containers. First measure real workload usage, identify each container's role, and confirm that its application can tolerate the proposed limit.

### 8.2 Live monitoring commands

Show live per-container CPU, memory, network, and block I/O:

~~~bash
docker stats
~~~

One-time snapshot:

~~~bash
docker stats --no-stream
~~~

Host memory and swap:

~~~bash
free -h
swapon --show
vmstat 1 5
~~~

CPU load and uptime:

~~~bash
uptime
top
~~~

Disk capacity and I/O:

~~~bash
df -hT
df -ih
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
iostat -xz 1 5
~~~

If `iostat` is unavailable, install the package providing it:

~~~bash
sudo apt update
sudo apt install -y sysstat
~~~

Check Docker's overall storage consumption:

~~~bash
docker system df
docker system df -v
~~~

### 8.3 Compose resource limits

Compose supports service resource controls, but the exact supported fields and behavior depend on the Compose implementation and deployment mode. For this single-host environment, use service-level limits only after measuring and testing them.

Illustrative Compose fragment (not a complete service definition and not applied to current containers):

~~~yaml
services:
  example:
    image: example/image:stable
    mem_limit: 512m
    cpus: 0.50
~~~

Before adopting limits:

1. Measure normal and peak memory use with `docker stats`.
2. Identify the application's minimum memory requirements.
3. Leave memory for Ubuntu, Docker, databases, and filesystem cache.
4. Avoid setting limits that cause repeated OOM kills or database instability.
5. Apply to one service at a time and monitor logs, health, and performance.

Inspect whether a container has limits configured:

~~~bash
docker inspect CONTAINER_NAME --format 'Memory={{.HostConfig.Memory}} NanoCPUs={{.HostConfig.NanoCpus}}'
~~~

A value of zero generally means no explicit limit is configured for that resource. Confirm the actual runtime configuration rather than inferring limits from a Compose file alone.

### 8.4 Resource management rules

- Monitor memory and swap before deploying another always-on service.
- Avoid running multiple memory-heavy AI or database workloads concurrently on the current hardware.
- Keep enough free disk space for database growth, image downloads, and updates.
- Do not prune images or volumes as a substitute for understanding disk usage.
- Investigate container restarts and OOM events before increasing limits or restarting repeatedly.

Check recent kernel OOM messages:

~~~bash
sudo journalctl -k --since "24 hours ago" | grep -iE 'out of memory|oom|killed process'
~~~

## 9. Maintenance and Updates

### 9.1 Update procedure

Update one Compose project at a time:

1. Confirm a recent, usable backup exists for its persistent data.
2. Read the service-specific update notes.
3. Check current container status and logs.
4. Pull the intended image versions.
5. Review the Compose configuration.
6. Apply the update.
7. Verify container health and application behavior.
8. Record the deployed image/version.

Example:

~~~bash
cd "$HOME/docker/n8n"
docker compose config --quiet
docker compose ps
docker compose pull
docker compose up -d
docker compose ps
docker compose logs --tail 100
~~~

This example updates the n8n stack; it is not a blanket instruction to update every service at once. Review service-specific compatibility and backup requirements first.

### 9.2 Image tag policy

The current inventory includes images using `latest`. This can change the deployed software version when an image is pulled.

For important services, prefer an explicit version tag after reviewing the service's upgrade policy. Record the tested version in the Compose file and update it deliberately. Do not change database major versions as part of an ordinary container refresh.

### 9.3 Cleanup

Inspect disk usage before removing anything:

~~~bash
docker system df
docker image ls
docker container ls -a
docker volume ls
~~~

A relatively conservative cleanup removes unused dangling images:

~~~bash
docker image prune
~~~

Do not run broad prune commands such as `docker system prune -a --volumes` as routine maintenance. They can remove resources needed for rollback or recovery. Never remove a volume or persistent data directory until its owner and backup have been confirmed.

## 10. Backup and Restore

This document covers Docker host configuration only. Each service must have its own tested backup and restore procedure.

At minimum, protect:

- Compose files and sanitized environment templates in GitHub.
- Actual `.env` files and secret material in a secure, separate backup.
- Persistent bind mounts and named volumes.
- Database-native backups (for example, logical MySQL and PostgreSQL dumps).
- Any Cloudflare Tunnel configuration and credentials, stored securely.

Before backup or restore work, identify the actual mounts and volumes:

~~~bash
docker compose ls
docker volume ls
docker inspect CONTAINER_NAME
~~~

Do not assume that copying a live database data directory is a consistent backup. Use the database's documented backup method and the service-specific procedure.

Restore must be tested on a separate location or controlled recovery environment before relying on it. See the service-specific documentation under the services section as it is added.

## 11. Troubleshooting

### Docker daemon is not running

~~~bash
sudo systemctl status docker --no-pager
sudo journalctl -u docker -n 100 --no-pager
sudo systemctl start docker
~~~

### Permission denied when using Docker

~~~bash
id
sudo docker ps
~~~

If `sudo docker ps` works but `docker ps` does not, the current user may not have Docker group access. Review the security implications in Section 4.3 before changing group membership.

### Compose reports an invalid configuration

Run from the project directory:

~~~bash
docker compose config --quiet
~~~

Review indentation, variable names, required environment variables, and the Compose file version/features. Do not publish resolved configuration output if it includes secrets.

### Container repeatedly restarts or becomes unhealthy

~~~bash
docker ps -a
docker logs --tail 200 CONTAINER_NAME
docker inspect CONTAINER_NAME
docker stats --no-stream
~~~

Check application logs, dependency availability, permissions on bind mounts, available memory, and disk capacity before recreating the container.

### Container cannot reach another service

~~~bash
docker network ls
docker network inspect NETWORK_NAME
docker inspect CONTAINER_NAME
~~~

Confirm both services share the intended network and use the correct Compose service name and internal container port. Do not solve a container-to-container connectivity problem by publishing a database port publicly.

### Disk space is unexpectedly low

~~~bash
df -hT
docker system df
sudo du -xhd1 /var/lib/docker 2>/dev/null | sort -h
sudo du -xhd1 "$HOME/docker" 2>/dev/null | sort -h
~~~

Do not manually delete files under Docker's data root. Identify the owning container, image, volume, or log and follow the relevant safe cleanup procedure.

## 12. Operational Verification Checklist

- [ ] Record Docker Engine and Compose versions after installation or upgrade.
- [ ] Confirm Docker starts automatically after reboot.
- [ ] Confirm the Docker data root and daemon configuration.
- [ ] Record the actual project directory tree.
- [ ] Verify `proxy` and `database` network properties and attachments.
- [ ] Confirm each Compose project validates with `docker compose config --quiet`.
- [ ] Confirm persistent mounts and volumes for every service.
- [ ] Confirm no database ports are unintentionally published.
- [ ] Record container image tags and deployed versions.
- [ ] Establish baseline CPU, memory, swap, and disk usage.
- [ ] Confirm service-specific backups and restore tests.
- [ ] Ensure secrets and persistent data are excluded from Git.

## 13. Related Documents

- [Base Server Configuration](../03%20%E2%80%94%20Base%20Server%20Configuration/README.md)
- [Remote Access and Networking](../04%20%E2%80%94%20Remote%20Access%20and%20Networking/README.md)
- [Server Architecture](../01%20%E2%80%94%20Hardware%20and%20Architecture/04-server-architecture.md)
- [Project Status](../../PROJECT_STATUS.md)

## 14. Official References

- [Docker Engine installation on Ubuntu](https://docs.docker.com/engine/install/ubuntu/)
- [Docker post-installation steps for Linux](https://docs.docker.com/engine/install/linux-postinstall/)
- [Docker Compose CLI reference](https://docs.docker.com/reference/cli/docker/compose/)
- [Docker Compose file reference](https://docs.docker.com/reference/compose-file/)
- [Docker resource constraints](https://docs.docker.com/engine/containers/resource_constraints/)
- [Docker packet filtering and firewalls](https://docs.docker.com/engine/network/packet-filtering-firewalls/)
