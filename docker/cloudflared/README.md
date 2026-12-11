# Cloudflare Tunnel — Installation and Deployment

## 1. Purpose

Cloudflare Tunnel provides secure remote access to services running on the home server without exposing the server's public IP address or opening inbound ports on the router.

This deployment uses:

- **Cloudflare Zero Trust:** Create and manage the tunnel.
- **Cloudflare Tunnel Token:** Authenticate the `cloudflared` container.
- **Docker Compose:** Deploy and manage the container.
- **Docker `proxy` network:** Allow `cloudflared` to communicate with other application containers.
- **Cloudflare DNS:** Route public hostnames to services through the tunnel.

The tunnel is remotely managed through the Cloudflare dashboard. The Docker container connects to Cloudflare using the tunnel token.

## 2. Prerequisites

Before deployment, ensure the following are available:

- Ubuntu Server installed and accessible through SSH.
- Docker Engine installed.
- Docker Compose plugin installed.
- A Cloudflare account.
- A domain managed by Cloudflare.
- An existing Docker network named `proxy`.

Check Docker:

```bash
docker --version
docker compose version
```

Check the Docker network:

```bash
docker network ls
```

If the `proxy` network does not exist, create it:

```bash
docker network create proxy
```

## 3. Create a Cloudflare Tunnel

### 3.1 Open Cloudflare Zero Trust

1. Log in to the [Cloudflare Dashboard](https://dash.cloudflare.com/).
2. Open the Zero Trust dashboard.
3. Navigate to **Networks → Connectors → Cloudflare Tunnels** (the dashboard navigation may change).
4. Select **Create a tunnel**.
5. Enter a descriptive name, for example:

   `home-server-tunnel`

6. Select **Cloudflared** as the connector type.
7. Continue to the connector installation instructions.

### 3.2 Obtain the Tunnel Token

1. Select the Docker installation option.
2. Cloudflare will provide a tunnel token.
3. Copy the token securely.

**Security:** The tunnel token is a secret credential. Never commit it to GitHub, share it publicly, or include it in documentation.

The token will be stored in the server's `.env` file.

## 4. Configure Public Hostnames

After creating the tunnel:

1. Open the tunnel in the Cloudflare Zero Trust dashboard.
2. Navigate to its **Public Hostnames** or published application routes section.
3. Add a hostname for each service that should be publicly reachable.
4. Configure the destination service using its Docker network hostname and internal port, where applicable.

Example:

| Setting | Example |
|---|---|
| Public hostname | `n8n.vidsikmultipurpose.com.np` |
| Service type | HTTP |
| Service URL | `http://n8n:5678` |

The example assumes the n8n container is reachable by the hostname `n8n` on the shared `proxy` network.

Use the actual internal hostname and port of each service. Do not use `localhost` for another container.

Cloudflare can create or configure the corresponding DNS route when publishing a hostname.

**Important:** A public hostname makes a service reachable through the internet. Configure Cloudflare Access or appropriate application authentication before exposing administrative services.

## 5. Repository Structure

The deployment files are maintained in the Home Server GitHub repository:

```text
home-server/
└── docker/
    └── cloudflared/
        ├── README.md
        ├── docker-compose.yml
        └── .env.example
```

The actual deployment directory on the Ubuntu server is:

```text
~/docker/cloudflared/
├── docker-compose.yml
└── .env
```

The repository contains the deployment configuration and documentation. The actual `.env` file remains on the server.

## 6. Docker Compose Configuration

The `docker-compose.yml` file:

```yaml
services:
  cloudflared:
    image: cloudflare/cloudflared:latest
    restart: unless-stopped
    command: tunnel --no-autoupdate run
    environment:
      - TUNNEL_TOKEN=${TUNNEL_TOKEN}
    networks:
      - proxy
    mem_limit: 256m

networks:
  proxy:
    external: true
```

### Configuration explanation

| Setting | Purpose |
|---|---|
| `image` | Uses the official Cloudflare Tunnel container image. |
| `restart` | Automatically restarts the container unless explicitly stopped. |
| `command` | Starts the remotely managed tunnel without automatic binary updates. |
| `TUNNEL_TOKEN` | Authenticates the connector with Cloudflare. |
| `proxy` | Connects the container to the shared Docker proxy network. |
| `external: true` | Uses the existing Docker network instead of creating a new one. |
| `mem_limit` | Limits the container memory to 256 MB. |

The `latest` image tag can change when a new image is released. Consider pinning a tested version when establishing a stricter upgrade policy.

## 7. Environment Variables

The `.env.example` file contains the required variable name and a placeholder:

```bash
TUNNEL_TOKEN=replace_with_your_cloudflare_tunnel_token
```

On the server, create the actual environment file:

```bash
cd ~/docker/cloudflared
cp .env.example .env
nano .env
```

Replace the placeholder with the real Cloudflare Tunnel token.

Save the file and restrict its permissions:

```bash
chmod 600 .env
```

Do not commit `.env` to GitHub.

## 8. Deployment

### 8.1 Prepare the Deployment Directory

Ensure the repository's Cloudflare deployment files are available in:

```text
~/docker/cloudflared/
```

If the directory is managed separately from the Git checkout, copy the deployment files there while preserving the existing server-side `.env` file.

### 8.2 Validate the Configuration

Run:

```bash
cd ~/docker/cloudflared
docker compose config --quiet
```

This validates the Compose configuration. It does not establish that the tunnel is connected.

### 8.3 Start Cloudflare Tunnel

Deploy the container:

```bash
docker compose up -d
```

### 8.4 Check Container Status

```bash
docker compose ps
```

The container should show a running state.

### 8.5 Inspect Logs

```bash
docker compose logs --tail 100
```

To follow logs continuously:

```bash
docker compose logs -f
```

Look for successful connection messages and investigate authentication, DNS, or network errors if the tunnel does not connect.

## 9. Verification

Verify the deployment in three places.

### Docker

```bash
docker compose ps
docker compose logs --tail 100
```

### Cloudflare Dashboard

1. Open Zero Trust.
2. Navigate to the Cloudflare Tunnels page.
3. Open `home-server-tunnel`.
4. Confirm that the connector is healthy or connected.

### Application Access

1. Open the configured public hostname in a browser.
2. Confirm that the expected application loads.
3. If Cloudflare Access is configured, verify that authentication is enforced.
4. Check the application container and tunnel logs if the connection fails.

A running container alone does not prove that the application hostname is configured correctly.

## 10. Container Management

Run these commands from the deployment directory:

```bash
cd ~/docker/cloudflared
```

| Operation | Command |
|---|---|
| Start | `docker compose start` |
| Stop | `docker compose stop` |
| Restart | `docker compose restart` |
| Deploy changes | `docker compose up -d` |
| View status | `docker compose ps` |
| View logs | `docker compose logs --tail 100` |
| Follow logs | `docker compose logs -f` |
| Stop and remove container | `docker compose down` |
| Pull image updates | `docker compose pull` |

`docker compose down` removes the container and Compose-managed network resources, but does not remove the external `proxy` network.

## 11. Maintenance and Updates

Periodically check the container status and logs.

To pull the latest image and recreate the container:

```bash
cd ~/docker/cloudflared
docker compose pull
docker compose up -d
```

Verify the deployment afterward:

```bash
docker compose ps
docker compose logs --tail 100
```

Do not update blindly if the server is handling critical services. Review the deployment after each update.

## 12. Backup and Restore

### 12.1 What Must Be Backed Up

The deployment depends on:

- `docker-compose.yml`
- The actual `.env` file containing the tunnel token.
- Cloudflare Zero Trust tunnel configuration.
- Public hostname and DNS route configuration.
- Relevant Cloudflare Access policies.

The Compose file and sanitized environment template are maintained in GitHub.

The actual `.env` file and Cloudflare credentials must be backed up securely outside GitHub.

### 12.2 Restore on a Rebuilt Server

1. Install Docker Engine and Docker Compose.
2. Restore or clone the Home Server repository.
3. Create the external `proxy` network if it does not already exist.
4. Restore the Cloudflare deployment directory.
5. Restore the actual `.env` file securely.
6. Set restrictive permissions on `.env`.
7. Validate the Compose configuration.
8. Deploy the container.
9. Verify the connector in Docker and Cloudflare.

Commands:

```bash
docker network create proxy
cd ~/docker/cloudflared
chmod 600 .env
docker compose config --quiet
docker compose up -d
docker compose ps
docker compose logs --tail 100
```

Only run `docker network create proxy` if the network does not already exist.

If the tunnel token has been revoked or rotated, update the server's `.env` file with the new token before deployment.

## 13. Troubleshooting

### Container is not running

```bash
docker compose ps
docker compose logs --tail 100
```

Check the Compose configuration and environment file.

### Tunnel authentication failure

- Confirm that the correct tunnel token is configured.
- Check whether the token has been revoked or rotated.
- Ensure the `.env` file is readable by Docker Compose.
- Restart the container after correcting the token.

### Application hostname does not load

- Confirm that the tunnel connector is healthy.
- Check the public hostname and DNS configuration in Cloudflare.
- Confirm that the destination hostname and port are correct.
- Ensure the destination application is running.
- Confirm that the application and Cloudflare Tunnel share a Docker network.
- Review Cloudflare Access policies if authentication or authorization is failing.

### Docker cannot resolve the destination container

Check network membership:

```bash
docker network inspect proxy
```

Ensure both `cloudflared` and the destination application are connected to the appropriate shared network.

## 14. Security Checklist

- [ ] Actual `.env` is not committed to GitHub.
- [ ] `.env` permissions are restricted to `600`.
- [ ] Tunnel token is stored securely.
- [ ] Administrative applications are protected by Cloudflare Access or application authentication.
- [ ] Only required public hostnames are configured.
- [ ] Docker services use