# Home Server: Samba File Sharing and Dual-Network Routing

## 1. Overview

This document describes the Samba file-sharing service and dual-network routing configuration on the Ubuntu home server.

The setup provides:

- Authenticated SMB file sharing from Android and other LAN devices.
- Simultaneous Ethernet and Wi-Fi connectivity.
- Ethernet as the preferred default network route.
- Wi-Fi as a secondary default route.
- Source-based policy routing so replies leave through the same interface that owns the destination server IP.
- UFW firewall protection for SMB access from the local network.
- Compatibility with Docker and Tailscale without exposing SMB to the public internet.

### Server details

| Item | Configuration |
|---|---|
| Hostname | `rabi-server` |
| Operating system | Ubuntu Server 26.04.1 LTS |
| Linux user | `rabikryadav` |
| Ethernet interface | `enp1s0` |
| Ethernet IPv4 | `192.168.1.18/24` |
| Wi-Fi interface | `wlp2s0` |
| Wi-Fi IPv4 | `192.168.1.9/24` |
| Default gateway | `192.168.1.1` |
| LAN subnet | `192.168.1.0/24` |
| SMB port | TCP `445` |
| Samba share | `Media` |
| Shared directory | `/home/rabikryadav/media` |
| Tailscale interface | `tailscale0` |

> **Security:** Never expose TCP port 445 to the public internet. Do not configure router port forwarding for SMB.

---

## 2. Network architecture

Both network interfaces remain connected to the same LAN subnet.

| Interface | Address | Priority |
|---|---|---|
| Ethernet (`enp1s0`) | `192.168.1.18` | Primary |
| Wi-Fi (`wlp2s0`) | `192.168.1.9` | Secondary |

The main routing table uses Ethernet as the preferred default route. Wi-Fi has a higher metric of `600`.

### Why policy-based routing is required

Both interfaces use the same subnet, `192.168.1.0/24`.

Without additional routing rules, Linux may select Ethernet for a reply even when a client connected to the server's Wi-Fi address. This can cause asymmetric routing and prevent an SMB connection from being established.

The solution is to create two dedicated routing tables:

| Routing table | ID | Interface | Source IP |
|---|---:|---|---|
| Ethernet | 101 | `enp1s0` | `192.168.1.18` |
| Wi-Fi | 102 | `wlp2s0` | `192.168.1.9` |

Source-based policy rules select the appropriate table for outgoing packets.

### Expected routing behaviour

- Traffic sourced from `192.168.1.18` uses Ethernet.
- Traffic sourced from `192.168.1.9` uses Wi-Fi.
- Normal outgoing traffic uses Ethernet while its preferred route is available.
- Wi-Fi has a secondary default route in the main table.

**Failover limitation:** The higher Wi-Fi metric provides route preference, not full internet-health monitoring. It does not independently detect every case where Ethernet remains physically connected but its gateway or internet connection has failed. The source-specific routing tables also do not constitute a complete health-checked failover system. Test failover before relying on it.

---

## 3. Netplan configuration

Netplan configuration file:

```text
/etc/netplan/00-installer-config.yaml
```

Back up the configuration before editing:

```bash
sudo cp /etc/netplan/00-installer-config.yaml \
  /etc/netplan/00-installer-config.yaml.backup
```

### Configuration

The following is the intended configuration structure. Preserve the actual Wi-Fi password locally; never commit it to GitHub.

```yaml
network:
  ethernets:
    enp1s0:
      dhcp4: false
      dhcp6: true
      addresses:
        - 192.168.1.18/24

      routes:
        - to: default
          via: 192.168.1.1

        - to: 192.168.1.0/24
          scope: link
          table: 101

        - to: default
          via: 192.168.1.1
          table: 101

      routing-policy:
        - from: 192.168.1.18/32
          table: 101
          priority: 100

      nameservers:
        addresses:
          - 1.1.1.1
          - 8.8.8.8

      match:
        macaddress: 98:29:a6:35:33:ce
      set-name: enp1s0

  version: 2

  wifis:
    wlp2s0:
      dhcp4: false
      dhcp6: true
      optional: true
      regulatory-domain: "NP"

      addresses:
        - 192.168.1.9/24

      routes:
        - to: default
          via: 192.168.1.1
          metric: 600

        - to: 192.168.1.0/24
          scope: link
          table: 102

        - to: default
          via: 192.168.1.1
          table: 102

      routing-policy:
        - from: 192.168.1.9/32
          table: 102
          priority: 110

      nameservers:
        addresses:
          - 1.1.1.1
          - 8.8.8.8

      access-points:
        "Super___fast":
          password: "REPLACE_WITH_YOUR_WIFI_PASSWORD"
```

**Important notes:**

- The Wi-Fi password above is a placeholder, not the actual password.
- Do not commit real Wi-Fi credentials.
- Keep the existing interface names and MAC address consistent with the server.
- The configuration shown retains DHCPv6, as in the existing setup.
- If the actual Netplan configuration is changed in the future, validate it before applying.

### Validate and apply safely

```bash
sudo netplan generate
sudo netplan try
```

Use `netplan try` so that an unconfirmed configuration can revert automatically. Keep an existing SSH session open and preferably have local console access during network changes.

After confirming the configuration:

```bash
sudo netplan status
```

---

## 4. Routing verification

### Check the main routing table

```bash
ip route show table main
```

Expected important entries:

```text
default via 192.168.1.1 dev enp1s0
default via 192.168.1.1 dev wlp2s0 metric 600
192.168.1.0/24 dev enp1s0
192.168.1.0/24 dev wlp2s0
```

### Check dedicated routing tables

```bash
ip route show table 101
ip route show table 102
```

Expected table 101:

```text
default via 192.168.1.1 dev enp1s0
192.168.1.0/24 dev enp1s0 scope link
```

Expected table 102:

```text
default via 192.168.1.1 dev wlp2s0
192.168.1.0/24 dev wlp2s0 scope link
```

### Check policy rules

```bash
ip rule show
```

Expected custom rules:

```text
100: from 192.168.1.18 lookup 101
110: from 192.168.1.9 lookup 102
```

Other system, Docker and Tailscale rules may also appear. Do not remove them.

### Test source-specific route selection

```bash
ip route get 192.168.1.3 from 192.168.1.18
ip route get 192.168.1.3 from 192.168.1.9
```

Expected:

| Source address | Expected interface | Table |
|---|---|---|
| `192.168.1.18` | `enp1s0` | 101 |
| `192.168.1.9` | `wlp2s0` | 102 |

Check normal outgoing traffic:

```bash
ip route get 1.1.1.1
```

Expected primary interface: `enp1s0`.

**Note:** Running `ip route get 192.168.1.3` without specifying a source checks the normal main routing table. It can correctly show Ethernet even when Wi-Fi source-based routing is working. Use the two source-specific commands above to verify the policy rules.

---

## 5. Install and configure Samba

Install the Samba server:

```bash
sudo apt update
sudo apt install samba -y
```

Create a Samba password for the existing Linux user:

```bash
sudo smbpasswd -a rabikryadav
```

This password is used for SMB authentication. It can be different from the Linux account password.

Back up the original Samba configuration:

```bash
sudo cp /etc/samba/smb.conf /etc/samba/smb.conf.backup
```

Edit the configuration:

```bash
sudo nano /etc/samba/smb.conf
```

Add this share definition at the end:

```ini
[Media]
   comment = Home Server Media
   path = /home/rabikryadav/media
   browseable = yes
   read only = no
   guest ok = no
   valid users = rabikryadav
   create mask = 0664
   directory mask = 0775
```

The share points to the existing media directory. It does not move or replace any files.

### Validate Samba configuration

```bash
testparm
```

Check that the `Media` share appears in the configuration output.

### Enable and start Samba

```bash
sudo systemctl enable --now smbd
```

```bash
sudo systemctl restart smbd
```

Check service status:

```bash
sudo systemctl status smbd
```

Check the SMB listening port:

```bash
sudo ss -tlnp | grep ':445'
```

The server should listen on TCP port 445.

---

## 6. Directory permissions

The shared directory is:

```text
/home/rabikryadav/media
```

The Samba user must have permission to traverse the home directory and read or write the shared directory.

Inspect permissions:

```bash
ls -ld /home/rabikryadav
ls -ld /home/rabikryadav/media
```

The existing setup uses:

- Home directory: owner `rabikryadav`, mode `750`.
- Media directory: owner `rabikryadav`, mode `775`.

Do not use `chmod -R 777` to solve permission issues. It grants unnecessary access and is not required for this setup.

---

## 7. UFW firewall configuration

UFW is enabled with incoming traffic denied by default.

SSH is allowed, and SMB is allowed only from the local IPv4 subnet.

Allow SMB from the LAN:

```bash
sudo ufw allow from 192.168.1.0/24 to any port 445 proto tcp
```

Check firewall status:

```bash
sudo ufw status verbose
```

Expected relevant rules:

```text
22/tcp   ALLOW IN Anywhere
445/tcp  ALLOW IN 192.168.1.0/24
```

The SSH rule may also appear for IPv6.

Do not:

- Disable UFW to troubleshoot SMB.
- Allow TCP 445 from `Anywhere`.
- Forward TCP 445 on the router.
- Expose SMB directly to the public internet.

The LAN firewall rule does not automatically authorize SMB over Tailscale. Remote access requires a separately considered firewall rule and must remain private.

---

## 8. Connect from Android

The built-in File Manager on the Redmi phone supports SMB network storage.

Use these connection settings:

| Field | Value |
|---|---|
| Protocol | SMB |
| Domain | Leave blank |
| Host | `192.168.1.9` |
| Port | `445` |
| Username | `rabikryadav` |
| Password | Samba password |
| Display name | Home Server Media |

The share name is:

```text
Media
```

If the File Manager asks for a share name or path, use `Media`.

The Ethernet address can also be used from LAN clients:

```text
192.168.1.18
```

Use the IP address corresponding to the interface that the client can reach.

---

## 9. Troubleshooting

### Check Samba service

```bash
sudo systemctl status smbd
```

Restart if necessary:

```bash
sudo systemctl restart smbd
```

### Check SMB listening port

```bash
sudo ss -tlnp | grep ':445'
```

### Check firewall

```bash
sudo ufw status verbose
```

### Check routing

```bash
ip rule show
ip route show table 101
ip route show table 102
```

### Test source-specific routing

```bash
ip route get 192.168.1.3 from 192.168.1.18
ip route get 192.168.1.3 from 192.168.1.9
```

### Capture SMB traffic

```bash
sudo tcpdump -ni any 'tcp port 445'
```

To monitor a particular Android device:

```bash
sudo tcpdump -ni any 'host 192.168.1.3 and tcp port 445'
```

A successful TCP connection normally shows a SYN, SYN-ACK and ACK handshake, followed by SMB data packets.

### Check Samba logs

```bash
sudo journalctl -u smbd --since "10 minutes ago"
```

### Check network interfaces

```bash
ip -br addr
```

### Check all routes

```bash
ip -4 route
ip -4 rule
```

---

## 10. Remove the SMB command-line client (optional)

The `smbclient` command-line program was useful for initial local testing. It is not required for the Samba server to provide SMB shares to Android devices.

If the package is installed and no longer needed:

```bash
sudo apt remove smbclient -y
```

Verify:

```bash
command -v smbclient
```

If the command is no longer found, the client utility has been removed. This does not uninstall the Samba server.

Do not run `sudo apt autoremove` solely for this purpose without reviewing the packages it proposes to remove.

---

## 11. Backup and recovery

Netplan backup:

```text
/etc/netplan/00-installer-config.yaml.backup
```

Samba backup:

```text
/etc/samba/smb.conf.backup
```

To restore the original Netplan file if a future edit causes problems:

```bash
sudo cp /etc/netplan/00-installer-config.yaml.backup \
  /etc/netplan/00-installer-config.yaml

sudo netplan generate
sudo netplan try
```

To restore the Samba configuration:

```bash
sudo cp /etc/samba/smb.conf.backup /etc/samba/smb.conf

sudo testparm
sudo systemctl restart smbd
```

Keep backups updated after making and verifying intentional configuration changes.

---

## 12. GitHub and credential security

This documentation is suitable for version control, but actual credentials and secrets must remain outside the repository.

Never commit:

- Wi-Fi passwords.
- Samba passwords.
- Private keys.
- Tailscale authentication keys.
- Other server credentials.

If sharing the actual Netplan file in a repository is necessary, replace the Wi-Fi password with a placeholder first.

The actual server configuration should remain protected with appropriate file permissions.

---

## 13. Current implementation status

| Feature | Status |
|---|---|
| Samba server installed | Complete |
| `Media` share configured | Complete |
| Samba authentication configured | Complete |
| UFW LAN-only SMB rule | Complete |
| Android File Manager connection | Tested successfully |
| Ethernet and Wi-Fi simultaneous operation | Configured |
| Source-based policy routing | Configured and verified |
| Ethernet preferred default route | Verified |
| Wi-Fi secondary default route | Configured |
| Internet-health-checked automatic failover | Not configured or tested |
| SMB over Tailscale | Not configured or tested |

### Final architecture

```text
                         Home LAN
                       192.168.1.0/24
                              |
                 +------------+------------+
                 |                         |
             Ethernet                    Wi-Fi
             enp1s0                     wlp2s0
          192.168.1.18                192.168.1.9
                 |                         |
                 +------------+------------+
                              |
                         rabi-server
                              |
                    Source-based routing
                      /             \
                 Table 101        Table 102
                 Ethernet          Wi-Fi
                      \             /
                       Samba Server
                        TCP 445
                            |
                     Media Share
                            |
              /home/rabikryadav/media
                            |
                   Android File Manager
```

**Result:** The server provides authenticated SMB access to the existing media directory over the local network, while keeping both network interfaces active and ensuring source-specific return routing.