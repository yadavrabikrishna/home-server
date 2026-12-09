# Remote Access and Networking

**Server:** rabi-server  
**Base domain:** vidsikmultipurpose.com.np

This document describes the private administration path (Tailscale), public application path (Cloudflare Tunnel), Docker proxy network, DNS/domain mapping, and Cloudflare Access. It distinguishes known deployment facts from details that require a fresh live verification.

## 1. Architecture Overview

There are two separate remote-access paths:

- **Private administration:** administrator device → Tailscale → server → SSH.
- **Public web applications:** browser → Cloudflare DNS/edge → Cloudflare Tunnel → cloudflared container → Docker proxy network → selected application.

Cloudflare Tunnel does not make every Docker service public. Only hostnames and origins configured in the tunnel should be routed.

## 2. Tailscale

Tailscale is installed and running as a host service. The server's last recorded Tailscale IPv4 address is 100.92.142.115.

| Item | Recorded value |
|---|---|
| Hostname | rabi-server |
| Tailscale IPv4 | 100.92.142.115 |
| Service | tailscaled |
| Intended use | Private remote administration, including SSH |
| Installation method | Exact installation command/method not retained |
| Tailnet ACL/grant policy | Not recorded |
| Key expiry / device approval settings | Not recorded |

### Verify status and connectivity

~~~bash
sudo systemctl status tailscaled
tailscale status
tailscale ip -4
tailscale netcheck
~~~

To inspect the active local configuration:

~~~bash
tailscale debug prefs
~~~

Review this output before sharing it; it may reveal network or account-related details. Never publish auth keys, node keys, reusable auth keys, or private credentials.

### Installation reference for a rebuild

Use the official Tailscale installation instructions for the current Ubuntu release rather than copying an old repository-specific command:

- [Tailscale Linux installation](https://tailscale.com/kb/1031/install-linux)

After installation, authenticate the machine using the intended tailnet account and its current device-approval policy. Do not place an authentication key in this repository or in shell history.

### Security notes

- Keep administrative access limited to trusted tailnet devices and users.
- Review the tailnet access policy (ACLs/grants) rather than relying only on network membership.
- Use SSH authentication in addition to Tailscale network access.
- Confirm the server's current Tailscale IP with tailscale ip -4; addresses can change if the node is removed and re-registered.

## 3. Cloudflare Tunnel

Cloudflare Tunnel is deployed as a Docker container. The last recorded container is:

~~~text
cloudflared-cloudflared-1
image: cloudflare/cloudflared:latest
~~~

It is connected to the Docker proxy network. The tunnel connector establishes an outbound connection to Cloudflare; services routed through it do not require direct inbound port forwarding on the home router.

### Verify the connector

~~~bash
docker ps --filter name=cloudflared
docker logs --tail 100 cloudflared-cloudflared-1
docker inspect cloudflared-cloudflared-1
~~~

Inspect the actual Compose project and mounted configuration before editing:

~~~bash
docker compose ls
~~~

Then change to the Cloudflare Compose directory and inspect its Compose file and sanitized configuration. The recorded host directory is ~/docker/cloudflared; do not assume the exact file names or tunnel mode without checking the live files.

### Credentials and configuration

Cloudflare Tunnel credentials and tokens must remain outside Git. Do not commit:

- Tunnel JSON credentials
- Tunnel tokens
- .env files containing secrets
- Account/API tokens
- Private origin credentials

Store only sanitized examples and non-secret operational instructions in the repository. Do not paste credentials into chat or documentation.

### Tunnel ingress routing

Maintain an explicit hostname-to-origin mapping. The origin must use the actual Docker service/container name and internal listening port reachable from the proxy network.

Do not guess the origin port or hostname. Inspect the live Cloudflare dashboard or the active tunnel configuration before documenting or changing a route.

## 4. Docker Proxy Network

A Docker bridge network named proxy exists and is used to connect the Cloudflare Tunnel connector with selected web applications.

Services recorded as connected to proxy include:

- cloudflared
- n8n
- phpMyAdmin

Inspect the network:

~~~bash
docker network inspect proxy
docker network ls
~~~

### Network design principles

- Attach only services that need to communicate with the tunnel connector.
- Use Docker service names/container DNS names for communication within the network.
- Use each application's internal container port as the tunnel origin port.
- Do not publish database ports just to make them reachable by another container.
- Keep database services on the appropriate database network.
- Review Compose ports mappings separately; network attachment does not automatically make a container private.

The proxy network is a Docker-level connectivity boundary, not an authentication layer. Use Cloudflare Access and application authentication where appropriate.

## 5. DNS and Domain Configuration

The base domain used for the server's public service hostnames is:

~~~text
vidsikmultipurpose.com.np
~~~

Known hostname mapping:

| Hostname | Destination | Recorded status |
|---|---|---|
| n8n.vidsikmultipurpose.com.np | n8n | Recorded as the current public service URL |
| mysql.vidsikmultipurpose.com.np | phpMyAdmin | Intended hostname; re-verify live DNS, tunnel route and Access policy |

### Typical Cloudflare Tunnel DNS flow

For a hostname routed through a named Cloudflare Tunnel, Cloudflare DNS is commonly configured to point the hostname to the tunnel's assigned target (often a UUID.cfargotunnel.com target). Use the Cloudflare dashboard's generated route or the documented tunnel command; do not invent the tunnel UUID or manually copy a target from another tunnel.

The intended request flow is:

~~~text
Client browser
    |
    | HTTPS hostname
    v
Cloudflare DNS and Edge
    |
    v
Cloudflare Tunnel
    |
    v
cloudflared container
    |
    v
Docker proxy network
    |
    v
Target application container
~~~

### DNS and route verification

For each hostname:

1. Confirm the DNS record exists in the correct Cloudflare zone.
2. Confirm it is associated with the intended tunnel.
3. Confirm the tunnel connector is healthy and online.
4. Confirm the tunnel ingress rule points to the correct Docker service and internal port.
5. Confirm the target container is connected to proxy and listening.
6. Test HTTPS from outside the home network.
7. Confirm Cloudflare Access behavior where required.

DNS resolution alone does not prove that the tunnel origin or application is healthy.

## 6. Cloudflare Access Policies

Cloudflare Access is the identity-aware access layer for applications that should not be open to every visitor. The exact active Access applications, policy names, identity providers, allowed email addresses/domains, session duration, and bypass rules have not been captured in the current repository record.

Do not document a policy as active until it has been checked in the Cloudflare Zero Trust dashboard.

### Recommended policy review

For administrative applications such as phpMyAdmin:

- Require authentication through the intended identity provider.
- Allow only explicitly authorized identities.
- Avoid broad Everyone or public bypass rules.
- Keep application-level authentication enabled.
- Review session duration and re-authentication requirements.
- Test both allowed and denied identities in a private/incognito browser session.

For n8n, decide whether the workflow editor should be restricted to trusted administrators. Do not assume that a public hostname is safe simply because it is behind a tunnel.

### Access verification checklist

- [ ] Confirm an Access application exists for each private/admin hostname.
- [ ] Confirm the hostname matches the intended application.
- [ ] Confirm the identity provider and allowed identity rules.
- [ ] Review bypass policies and service-authentication policies.
- [ ] Test an authorized user.
- [ ] Test an unauthorized or logged-out visitor.
- [ ] Confirm application authentication remains enabled.
- [ ] Record the policy name and verification date without recording secrets.

## 7. Security and Exposure Checks

- Do not expose MySQL 3306 or PostgreSQL 5432 directly to the public internet.
- Keep SSH private or tightly restricted; prefer Tailscale for remote administration.
- Do not expose Docker's daemon socket or API.
- Keep tunnel credentials and Tailscale keys outside Git.
- Review all Compose ports mappings and host listening sockets.
- Use Cloudflare Access for administrative web interfaces.
- Test from an external network; a successful local request does not prove public routing or access protection.

Useful host checks:

~~~bash
sudo ss -lntup
docker ps --format 'table {{.Names}}\t{{.Ports}}\t{{.Status}}'
docker network inspect proxy
tailscale status
~~~

Review outputs before sharing them because they can reveal internal addresses and exposed services.

## 8. Change Procedure for a New Public Service

1. Deploy the service in its own Compose project or the appropriate existing project.
2. Confirm its internal listening port and health.
3. Attach it to proxy only if Cloudflare Tunnel must reach it.
4. Add the hostname-to-origin route to the intended tunnel.
5. Create or update the Cloudflare DNS route using the dashboard or supported tunnel workflow.
6. Create a Cloudflare Access application and restrictive policy if the service is private or administrative.
7. Test DNS, tunnel health, origin connectivity, HTTPS, authorized access, and denied access.
8. Update the domain mapping and this document with the verified details.

Do not make a service public merely by adding a DNS record. The tunnel ingress route and Access policy must also be correct.

## 9. Related Documents

- [Network and Internet Configuration](../01%20%E2%80%94%20Hardware%20and%20Architecture/03-network-and-internet.md)
- [Domain and Subdomain Mapping](../01%20%E2%80%94%20Hardware%20and%20Architecture/05-domain-and-subdomain-mapping.md)
- [Server Architecture](../01%20%E2%80%94%20Hardware%20and%20Architecture/04-server-architecture.md)
- [Base Server Configuration](../03%20%E2%80%94%20Base%20Server%20Configuration/README.md)
