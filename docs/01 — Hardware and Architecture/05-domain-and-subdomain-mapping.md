# Domain and Subdomain Mapping

## 1. Purpose

This document records the domain names used to access services hosted on the home server and identifies the intended routing path for each hostname.

The domain used for the current home-server services is:

- Base domain: `vidsikmultipurpose.com.np`

Cloudflare DNS and Cloudflare Tunnel are used for external access to selected services. Tailscale is used for private server administration.

> This document records the mappings currently known from the project configuration. A hostname being listed here does not, by itself, prove that its DNS record, tunnel route, origin service, TLS configuration, or access policy is currently working.

## 2. Domain Mapping

| Hostname | Full URL | Destination service | Access path | Status |
|---|---|---|---|---|
| `n8n.vidsikmultipurpose.com.np` | https://n8n.vidsikmultipurpose.com.np | n8n | Cloudflare Tunnel → Docker `proxy` network → n8n | Recorded as current service URL |
| `mysql.vidsikmultipurpose.com.np` | https://mysql.vidsikmultipurpose.com.np | phpMyAdmin | Intended Cloudflare Tunnel → Docker `proxy` network → phpMyAdmin | Intended hostname; re-verify routing and Access policy |

No root-domain website or other subdomain mapping is documented here because its home-server origin has not been confirmed.

## 3. Request Flow

### n8n

```text
Browser
  |
  | HTTPS: n8n.vidsikmultipurpose.com.np
  v
Cloudflare DNS / Edge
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
n8n container
```

### phpMyAdmin

```text
Browser
  |
  | HTTPS: mysql.vidsikmultipurpose.com.np
  v
Cloudflare DNS / Edge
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
phpMyAdmin container
  |
  v
Docker database network
  |
  v
MySQL container
```

The phpMyAdmin route is an intended design and must be checked against the active Cloudflare Tunnel ingress rules and Cloudflare Access application policy. Do not expose the MySQL database port directly to the public internet.

## 4. DNS and Tunnel Responsibilities

| Component | Responsibility |
|---|---|
| Domain registrar | Domain registration and renewal |
| Cloudflare DNS | DNS records for hostnames managed through Cloudflare |
| Cloudflare Tunnel | Secure outbound tunnel from the home server to Cloudflare |
| `cloudflared` container | Runs the tunnel connector on the server |
| Docker `proxy` network | Internal connectivity between the tunnel connector and web application containers |
| Cloudflare Access | Identity-based access control for applications when configured |

Cloudflare Tunnel avoids the need to forward application ports from the home router for services routed through the tunnel. It does not replace application authentication, authorization, or secure configuration.

## 5. Private Administration

Tailscale is separate from the public hostname mappings above.

| Item | Value |
|---|---|
| Server hostname | `rabi-server` |
| Tailscale IPv4 | `100.92.142.115` |
| Typical administration protocol | SSH |
| Intended use | Private remote administration |

Do not publish Tailscale authentication keys, node keys, or other credentials in this repository.

## 6. Security Requirements

- Do not publish MySQL port 3306 directly to the internet.
- Restrict phpMyAdmin behind Cloudflare Access or another verified authentication boundary.
- Keep application-level authentication enabled.
- Use HTTPS for public hostnames.
- Keep Cloudflare Tunnel credentials outside Git.
- Do not commit real environment files, passwords, tokens, or API keys.
- Review Cloudflare DNS, tunnel ingress rules, and Access policies when adding or changing a hostname.
- Test both authorized and unauthorized access after changing an Access policy.

## 7. Verification Checklist

Run through this checklist when a hostname is added or changed:

- [ ] Confirm the hostname exists in the intended Cloudflare DNS zone.
- [ ] Confirm the DNS record targets the correct Cloudflare Tunnel.
- [ ] Confirm the tunnel is healthy and its connector is online.
- [ ] Confirm the tunnel ingress rule uses the correct internal service name and container port.
- [ ] Confirm the target container is running and reachable on the `proxy` network.
- [ ] Confirm HTTPS works for the hostname.
- [ ] Confirm Cloudflare Access is enabled where required.
- [ ] Test access using an authorized account.
- [ ] Test that an unauthorized or logged-out visitor is blocked where required.
- [ ] Confirm that no database port is exposed directly to the public internet.

## 8. Adding a New Subdomain

Before adding a new service:

1. Choose the hostname under `vidsikmultipurpose.com.np`.
2. Deploy the service in an appropriate Docker Compose project.
3. Attach the service to the `proxy` network only if it needs Cloudflare Tunnel access.
4. Add a Cloudflare Tunnel ingress rule that points to the correct Docker service name and internal port.
5. Configure a Cloudflare DNS route for the hostname.
6. Configure Cloudflare Access for private or administrative applications.
7. Test the hostname, TLS, authentication, and service behavior.
8. Update this document with the hostname, destination, access path, and verification date.

Do not guess the container port or service name. Read them from the actual Compose configuration.

## 9. Change Log

| Date | Change |
|---|---|
| 2026-12-08 | Documented the known n8n hostname and intended phpMyAdmin hostname. |

## 10. Related Documents

- [Server Architecture](./04-server-architecture.md)
- [Network and Internet Setup](./03-network-and-internet.md)
