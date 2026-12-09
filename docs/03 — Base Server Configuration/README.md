# Base Server Configuration

**Host:** rabi-server  
**Operating system:** Ubuntu Server 26.04.1 LTS  
**Timezone:** Asia/Kathmandu

This document records host-level operational settings and provides safe inspection and maintenance procedures. Confirmed configuration is distinguished from settings that still need live verification.

## 1. Configuration Status

| Area | Recorded state | Verification status |
|---|---|---|
| Timezone | Asia/Kathmandu | Recorded as configured |
| UFW firewall | Current enabled/disabled state and rules not recorded | Needs verification |
| SSH security | SSH is available and used remotely; hardening values not recorded | Needs verification |
| Swap | Approximately 3.3 GiB configured; last observation showed it mostly unused | Size/use recorded; backing device and persistence need verification |
| Automatic security updates | Configuration not recorded | Needs verification |
| Disk monitoring | No confirmed SMART monitoring configuration recorded | Needs verification |

Do not treat recommended settings in this guide as proof that they are already enabled on the server.

## 2. Timezone

The server timezone is Asia/Kathmandu.

Check the current setting:

~~~bash
timedatectl
timedatectl show --property=Timezone --value
date
~~~

To set it on a newly installed or rebuilt host:

~~~bash
sudo timedatectl set-timezone Asia/Kathmandu
~~~

Verify that the system clock is synchronized:

~~~bash
timedatectl status
~~~

## 3. Firewall (UFW)

The current UFW installation state, enabled state, and active rules have not yet been captured. Inspect before making changes:

~~~bash
sudo ufw status verbose
sudo ufw status numbered
sudo systemctl status ufw
~~~

### Recommended approach before enabling UFW

Because this server is administered over SSH and also runs Docker services:

1. Confirm the SSH port and the interface/address used for administration.
2. Keep the current SSH session open.
3. Add an allow rule for the actual SSH access path before enabling the firewall.
4. If SSH is used over Tailscale, verify the Tailscale interface and access path as well as LAN access.
5. Review Docker-published ports separately. Docker-managed packet-filter rules can affect how traffic interacts with UFW; UFW alone must not be treated as proof that container ports are unreachable.
6. Enable UFW only after reviewing the complete ruleset and confirming an alternative recovery path.

Example commands below are templates, not commands to run blindly:

~~~bash
# Example only: allow the standard SSH service
sudo ufw allow OpenSSH

# Review before enabling
sudo ufw show added
sudo ufw status verbose

# Enable only after confirming required access is allowed
sudo ufw enable
~~~

Do not reset UFW or delete existing rules without first recording the current rules and confirming the intended replacement policy.

### Docker firewall considerations

- Do not publish database ports such as MySQL 3306 or PostgreSQL 5432 to the public internet.
- Review each Compose ports mapping. Prefer internal Docker networks for service-to-service communication.
- A container being attached to a private Docker network does not by itself prove that its host port is not published.
- Verify exposure from both the host and an external network when changing firewall or Docker networking.

## 4. SSH Security

SSH is installed/available and has been used successfully for remote administration. The current effective SSH hardening settings have not been captured, so password authentication, root login, allowed users, and authentication methods must be inspected rather than assumed.

Inspect the service and effective configuration:

~~~bash
systemctl status ssh
sudo sshd -t
sudo sshd -T
sudo ss -lntp | grep ssh
~~~

Review configuration files:

- /etc/ssh/sshd_config
- /etc/ssh/sshd_config.d/

### Security baseline to review

- Use SSH public-key authentication for administrator accounts.
- Disable direct root login.
- Restrict SSH access to intended users where operationally practical.
- Avoid exposing SSH to the public internet; prefer Tailscale or a carefully restricted LAN/VPN path.
- Keep the SSH server and host packages updated.
- Preserve a working session while testing changes.

These are recommended controls, not a record of the current effective configuration.

### Safe change procedure

1. Back up the SSH configuration files.
2. Make one change at a time.
3. Validate with sudo sshd -t.
4. Inspect the effective values with sudo sshd -T.
5. Reload with sudo systemctl reload ssh only after validation.
6. Open and test a second SSH connection before closing the original session.

Never commit SSH private keys, host private keys, passwords, or authentication tokens.

## 5. Swap Configuration

The last recorded system observation showed approximately 3.3 GiB of swap, mostly unused. The backing type (swapfile or partition), exact path/device, and persistence configuration have not been confirmed.

Inspect current memory and swap:

~~~bash
free -h
swapon --show
cat /proc/swaps
grep -vE '^\s*(#|$)' /etc/fstab
~~~

Check memory pressure and kernel activity:

~~~bash
vmstat 1 5
~~~

For a new host, configure swap according to available disk space and workload. This server has limited RAM, so swap can provide a safety margin during memory pressure, but it is not a replacement for RAM and may be slow on a mechanical HDD.

Do not recreate, resize, or disable existing swap until its backing file/device and /etc/fstab entry are identified. Do not copy a generic swapfile creation command over an existing configuration.

## 6. Automatic Security Updates

The current unattended-upgrades status and update policy have not been recorded. Inspect:

~~~bash
dpkg-query -W unattended-upgrades 2>/dev/null
systemctl status unattended-upgrades
sudo grep -R --no-filename -E 'Unattended-Upgrade|Update-Package-Lists|Automatic-Reboot' /etc/apt/apt.conf.d/
~~~

On Ubuntu, unattended-upgrades can apply security updates automatically when configured. Review its policy before enabling it, especially automatic reboot behavior.

A typical installation command (only if the package is absent and automatic updates are desired) is:

~~~bash
sudo apt update
sudo apt install unattended-upgrades
sudo dpkg-reconfigure unattended-upgrades
~~~

Inspect logs:

~~~bash
sudo journalctl -u unattended-upgrades
sudo less /var/log/unattended-upgrades/unattended-upgrades.log
~~~

Do not enable unattended reboots without deciding an acceptable maintenance window and recovery approach. Record the effective configuration after verification.

## 7. Storage and Disk Monitoring

The server uses a Toshiba MQ01ABD1 1 TB rotational HDD. The root filesystem is on LVM. See [RAM and Storage Configuration](../01%20%E2%80%94%20Hardware%20and%20Architecture/02-ram-and-storage.md) for the recorded disk and memory details.

### Routine capacity checks

~~~bash
df -hT
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
sudo pvs
sudo vgs
sudo lvs
~~~

Check inode usage as well as free space:

~~~bash
df -ih
~~~

Find large directories without deleting anything:

~~~bash
sudo du -xhd1 /var 2>/dev/null | sort -h
sudo du -xhd1 /home 2>/dev/null | sort -h
~~~

### SMART health monitoring

SMART monitoring installation and scheduled tests are not yet confirmed. Inspect the package and drive support:

~~~bash
dpkg-query -W smartmontools 2>/dev/null
sudo smartctl --scan
sudo smartctl -a /dev/sda
~~~

If smartmontools is not installed, it can be installed with:

~~~bash
sudo apt update
sudo apt install smartmontools
~~~

Use the device path returned by smartctl --scan; /dev/sda is the last recorded disk name and may change. Review SMART attributes and the drive's self-test log. A healthy SMART report does not guarantee that a disk will not fail.

Do not start long self-tests during heavy workloads. Keep independent backups of important application data; disk monitoring is not a backup.

## 8. Operational Verification Checklist

- [ ] Confirm timezone is Asia/Kathmandu and clock synchronization is healthy.
- [ ] Record UFW installed/enabled state and complete active rules.
- [ ] Verify required SSH access before making firewall changes.
- [ ] Record effective SSH authentication and root-login settings.
- [ ] Confirm swap size, backing device/file, and persistence.
- [ ] Confirm unattended-upgrades installation and effective security-update policy.
- [ ] Decide whether automatic reboot is disabled or controlled by a maintenance window.
- [ ] Record filesystem and inode capacity.
- [ ] Confirm SMART support and monitoring schedule for the HDD.
- [ ] Verify recent backups independently of disk-health monitoring.

## 9. Related Documents

- [Ubuntu Server Installation](../02%20%E2%80%94%20Ubuntu%20Server%20Installation/README.md)
- [RAM and Storage Configuration](../01%20%E2%80%94%20Hardware%20and%20Architecture/02-ram-and-storage.md)
- [Remote Access and Networking](../04%20%E2%80%94%20Remote%20Access%20and%20Networking/README.md)
