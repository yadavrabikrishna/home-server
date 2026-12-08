
# Network and Internet Configuration

## Network Interfaces

| Interface | Hardware / Purpose | IPv4 Address | Assignment |
|---|---|---|---|
| `enp1s0` | Ethernet | `192.168.1.18/24` | Static |
| `wlp2s0` | Qualcomm Atheros QCA9377 Wi-Fi | `192.168.1.9/24` | Static |
| `tailscale0` | Tailscale VPN | `100.92.142.115/32` | Tailscale-managed |

## Local Network

| Property | Value |
|---|---|
| Subnet | `192.168.1.0/24` |
| Default gateway | `192.168.1.1` |
| Ethernet interface | `enp1s0` |
| Wi-Fi interface | `wlp2s0` |
| Wi-Fi MAC address | `f8:28:19:40:b8:d1` |
| Wi-Fi SSID | `Super___fast` |

## IP Address Configuration

Both Ethernet and Wi-Fi use static IPv4 addresses configured through Netplan.

- Ethernet: `192.168.1.18/24`
- Wi-Fi: `192.168.1.9/24`

Wi-Fi IPv4 is configured manually because the router does not provide DHCP address reservation.

**Important:** The static Wi-Fi address must be excluded from the router's DHCP allocation range to prevent address conflicts.

## Routing

The server has two default IPv4 routes:

| Interface | Gateway | Metric | Priority |
|---|---|---:|---|
| Ethernet | `192.168.1.1` | Default | Primary |
| Wi-Fi | `192.168.1.1` | 600 | Secondary |

Ethernet is preferred for normal network traffic. Wi-Fi provides an additional network connection.

## DNS

Configured DNS servers:

- `1.1.1.1` — Cloudflare DNS
- `8.8.8.8` — Google Public DNS

Tailscale also provides its own DNS configuration.

## Network Management

| Component | Configuration |
|---|---|
| Network configuration | Netplan |
| Network backend | systemd-networkd |
| Netplan configuration | `/etc/netplan/00-installer-config.yaml` |
| NetworkManager | Inactive |
| systemd-networkd | Active |

## Wi-Fi Hardware

| Property | Value |
|---|---|
| Adapter | Qualcomm Atheros QCA9377 |
| Driver | `ath10k_pci` |
| MAC address | `f8:28:19:40:b8:d1` |

## Connectivity Verification

Verified on 2026-12-08:

- Router connectivity: Passed
- Public IP connectivity: Passed
- DNS resolution: Passed
- Static Wi-Fi IPv4 assignment: Passed
- Ethernet primary route: Passed
- Wi-Fi secondary route: Passed
