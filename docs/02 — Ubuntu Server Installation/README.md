# Ubuntu Server Installation

**Host:** `rabi-server`  
**Operating system:** Ubuntu Server 26.04.1 LTS  
**Kernel recorded:** `7.0.0-44-generic`  
**Timezone:** `Asia/Kathmandu`  
**Main user:** `rabikryadav`

This document records the Ubuntu Server installation and host-level configuration. It separates confirmed facts from installation details that were not retained. Do not treat an item marked **Not recorded** as a verified setting.

## 1. Installation Overview

| Item | Recorded value |
|---|---|
| Distribution | Ubuntu Server 26.04.1 LTS |
| Architecture | 64-bit x86-64 |
| Hostname | `rabi-server` |
| Main user | `rabikryadav` |
| Timezone | `Asia/Kathmandu` |
| Kernel (last recorded) | `7.0.0-44-generic` |
| Network management | Netplan with `systemd-networkd` |
| Remote administration | SSH over the LAN and Tailscale |

The server is installed on an Acer Aspire ES1-523-DG laptop. See [Hardware Specifications](../01%20%E2%80%94%20Hardware%20and%20Architecture/01-hardware-specifications.md) for hardware details.

## 2. BIOS / UEFI Configuration

### Confirmed working configuration

The Acer Aspire ES1-523 initially presented a boot-media compatibility problem during installation: it appeared to boot only MBR/Legacy-style media, while the intended installation was GPT with UEFI. This was resolved. The installed server now boots successfully using **UEFI + GPT with Secure Boot enabled**.

This is an important installation lesson: the laptop should not be documented as MBR-only. The installer media boot mode, firmware boot mode, and disk partitioning scheme must be compatible with one another.

| Setting | Current / confirmed state |
|---|---|
| Firmware | Acer firmware version V1.04 |
| Boot mode | UEFI |
| Disk partition table | GPT |
| Secure Boot | Enabled |
| Installed boot layout | EFI System Partition mounted at `/boot/efi` |
| Legacy/CSM mode | Not recorded; do not assume its exact setting |
| Boot order / F12 boot menu | Exact settings used during the original fix were not recorded |
| SATA/storage controller mode | Not recorded |
| AMD-V | CPU supports AMD-V; exact firmware toggle state was not recorded |

### Installation and boot-media guidance

For a future reinstall:

1. Prepare the Ubuntu Server installer USB for **GPT partitioning and UEFI boot** (for example, in Rufus choose the GPT partition scheme and UEFI target when those options are available).
2. Open the Acer firmware setup and ensure the machine is configured to boot in UEFI mode.
3. Use the one-time boot menu and select the USB's **UEFI** boot entry, rather than a Legacy/MBR entry.
4. Keep Secure Boot enabled; the current Ubuntu installation has successfully booted with it enabled.
5. In the Ubuntu installer, use a GPT disk layout with an EFI System Partition. The current installation also has a separate `/boot` partition and an LVM physical volume for the root logical volume.
6. After installation, verify that the machine boots from the internal disk in UEFI mode and that Secure Boot remains enabled.

**Historical detail not yet captured:** the exact BIOS menu changes and exact Rufus/USB-writing options used to resolve the original boot issue were not retained in the available setup notes. The steps above are the recommended repeatable UEFI/GPT procedure, not a claim that every menu option was recorded verbatim from the original installation.

### Verify the live configuration

Run these commands from Ubuntu:

```bash
# Confirm UEFI boot mode
if [ -d /sys/firmware/efi ]; then
  echo "Booted in UEFI mode"
else
  echo "Booted in Legacy BIOS mode"
fi

# Inspect the disk partition table (look for "gpt")
sudo parted -l

# Check Secure Boot state (requires mokutil)
mokutil --sb-state

# Inspect EFI boot entries
sudo efibootmgr -v
```

Do not change firmware settings without a specific reason. Before reinstalling, record the actual firmware menu values and verify the boot mode, GPT partition table, and Secure Boot state from the operating system.

## 3. Disk Partitioning

### Current observed layout

The following is the last recorded partition layout. It describes the current installed system, not necessarily every choice made in the original installer.

| Device | Approximate size | Type / role | Mount point |
|---|---:|---|---|
| `/dev/sda1` | 1 GB | EFI System Partition (vfat) | `/boot/efi` |
| `/dev/sda2` | 2 GB | Linux filesystem (ext4) | `/boot` |
| `/dev/sda3` | 928.5 GB | LVM2 physical volume | Used by Ubuntu LVM |
| `ubuntu--vg-ubuntu--lv` | Varies by observed report | Logical volume (ext4) | `/` |

The root filesystem is managed through LVM. Reported root filesystem sizes have differed between system snapshots; use fresh `lsblk`, `pvs`, `vgs`, `lvs`, and `df -hT` output before planning storage changes.

### Important storage precautions

- Do not format, delete, or recreate partitions as part of routine maintenance.
- Do not remove or recreate the LVM volume group or logical volume without a verified backup and a specific migration plan.
- Before reinstalling Ubuntu, identify and back up all persistent Docker data and configuration stored outside Git.
- A new installation should not be assumed to preserve the existing LVM layout automatically.

### Commands to inspect the current layout

```bash
lsblk -o NAME,SIZE,TYPE,FSTYPE,FSVER,MOUNTPOINTS
sudo fdisk -l
sudo pvs
sudo vgs
sudo lvs
df -hT
```

## 4. User and Hostname

| Setting | Current value |
|---|---|
| Hostname | `rabi-server` |
| Main administration user | `rabikryadav` |

Check the live values with:

```bash
hostnamectl
whoami
id
getent passwd rabikryadav
```

The account name is not a substitute for a record of its sudo-group membership. Verify permissions with:

```bash
groups rabikryadav
sudo -l -U rabikryadav
```

For a fresh installation, create a dedicated non-root administration user during setup, grant administrative privileges only as required, and use that account for normal administration.

## 5. Network Configuration

The server currently uses static IPv4 addresses on both network interfaces. DHCPv6 is enabled in the Netplan configuration.

| Interface | Connection | IPv4 address | Role |
|---|---|---|---|
| `enp1s0` | Ethernet | `192.168.1.18/24` | Preferred/default route |
| `wlp2s0` | Wi-Fi | `192.168.1.9/24` | Secondary route (metric 600) |
| `tailscale0` | Tailscale | `100.92.142.115/32` | Private remote access |

Gateway: `192.168.1.1`  
DNS resolvers configured: `1.1.1.1`, `8.8.8.8`

The current configuration is stored in:

```text
/etc/netplan/00-installer-config.yaml
```

The static IPv4 configuration and route priority were confirmed to persist after a server reboot on 2026-12-09. The Wi-Fi address is not reserved in the router; check the router's DHCP pool to prevent an address conflict.

Network configuration is documented in more detail in [Network and Internet](../01%20%E2%80%94%20Hardware%20and%20Architecture/03-network-and-internet.md).

### Inspect and validate networking

```bash
ip -br address
ip route
resolvectl status
sudo netplan get
sudo netplan generate
```

When editing Netplan, preserve a working SSH session and use `sudo netplan try` before applying a change permanently. Do not paste Wi-Fi passwords, private keys, or other credentials into GitHub documentation.

## 6. SSH Installation and Configuration

SSH is available and has been used successfully for remote administration, including access over Tailscale.

The exact installation-time choices and the current contents of `sshd_config` have not been captured in this document. Verify the live configuration before recording settings such as password authentication, root login, allowed users, or firewall rules.

### Inspect SSH

```bash
systemctl status ssh
ssh -V
sudo sshd -T
sudo ss -lntp | grep ':22'
```

Review the effective SSH configuration, including any files under:

```text
/etc/ssh/sshd_config
/etc/ssh/sshd_config.d/
```

After any SSH configuration change:

1. Validate syntax with `sudo sshd -t`.
2. Keep the existing SSH session open.
3. Reload the service with `sudo systemctl reload ssh` if validation succeeds.
4. Test a second SSH connection before closing the original session.

Use SSH keys where practical. Never commit private keys, passwords, host private keys, or credential material to this repository.

## 7. System Updates and Essential Packages

Ubuntu Server is installed and running. The exact date of the initial installation and a complete list of packages installed during the initial setup were not retained.

Docker Engine, Docker Compose, and Tailscale are installed on the current server. Their deployment and versions are tracked in the repository's project status and service documentation.

### Check update status

```bash
sudo apt update
apt list --upgradable
```

Apply updates during a maintenance window after reviewing the proposed changes:

```bash
sudo apt upgrade
```

Reboot only when required (for example, after a kernel or core system update), and verify services after reboot:

```bash
uptime
systemctl --failed
docker ps
systemctl status ssh
systemctl status tailscaled
```

### Useful base administration utilities

For a fresh installation, common administration tools include:

- `openssh-server` — remote shell access
- `curl` and `wget` — retrieve resources and test endpoints
- `ca-certificates` — trusted TLS certificates
- ` gnupg` — package-signing key operations
- ` vim` or `nano` — terminal text editing
- `htop` — process and resource inspection
- `unzip` — archive extraction
- `net-tools` — legacy network diagnostic commands, only if needed

This is a suggested utility list, not a claim that every package is installed. Check before installing:

```bash
dpkg-query -W -f='${binary:Package}\n' openssh-server curl wget ca-certificates gnupg vim nano htop unzip net-tools 2>/dev/null
```

Install only the tools required for the intended workflow. Prefer Ubuntu's package repositories and review package changes before confirming installation.

## 8. Post-installation Verification Checklist

Use this checklist after a fresh installation or major host-level change:

- [ ] Confirm Ubuntu release and kernel with `lsb_release -a` and `uname -r`.
- [ ] Confirm hostname and administration user.
- [ ] Confirm UEFI boot and inspect the EFI, boot, and root/LVM layout.
- [ ] Confirm timezone with `timedatectl`.
- [ ] Confirm Netplan configuration and both network interfaces.
- [ ] Confirm default route priority and DNS resolution.
- [ ] Confirm SSH service and test a second remote connection.
- [ ] Apply available system updates.
- [ ] Confirm Docker and Tailscale services after reboot.
- [ ] Confirm all expected containers and persistent mounts.
- [ ] Confirm backups exist before any storage or data migration.

## 9. Information to Capture for a Complete Installation Record

The following historical details were not available when this document was prepared. Capture them during the next planned maintenance or reinstall rather than guessing:

- Original Ubuntu installer date and installation media/source.
- BIOS settings used at installation, including Secure Boot and boot order.
- Whether the installer used the default LVM layout or custom partition sizes.
- Whether OpenSSH Server was selected in the installer or installed afterward.
- SSH hardening settings and firewall policy.
- Initial package selections and the first post-install update/reboot record.

Do not run a new installation or alter partitions merely to fill these documentation gaps.
