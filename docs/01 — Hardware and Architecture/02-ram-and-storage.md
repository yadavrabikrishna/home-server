
# RAM and Storage Configuration

This document records the installed memory and storage configuration of the Acer Aspire ES1-523 home server.

## 1. RAM Configuration

### Installed Memory

The system currently has one 4 GB Kingston DDR3 SODIMM memory module installed.

| Property | Value |
|---|---|
| Installed capacity | 4 GB |
| Manufacturer | Kingston |
| Part number | ACR16D3LS1KBGR/4G |
| Memory type | DDR3 |
| Form factor | SODIMM |
| Module speed | 1600 MT/s (reported) |
| Configured memory speed | 667 MT/s (reported by firmware) |
| Voltage | 1.35 V |
| Rank | Single rank |
| Installed modules | 1 |
| Reported memory slots | 2 |

### Memory Capacity

The system firmware reports:

- Maximum memory per module: 8 GB
- Maximum total memory: 16 GB
- Number of memory devices: 2
- Currently populated slots: 1
- Empty slots: 1

These are firmware-reported limits. Actual upgrade compatibility should be confirmed before purchasing memory.

### Current Memory Usage

At the time of inspection:

| Metric | Value |
|---|---:|
| Total usable memory | 3.0 GiB |
| Used memory | 1.6 GiB |
| Free memory | 186 MiB |
| Available memory | 1.4 GiB |
| Swap total | 3.3 GiB |
| Swap used | 28 KiB |

The operating system reports less usable memory than the installed module's nominal 4 GB capacity.

### Upgrade Plan

RAM expansion is planned to provide more capacity for Docker containers and additional self-hosted services.

The exact upgrade configuration will be documented after module compatibility is verified and the upgrade is completed.

## 2. Storage Configuration

### Primary Disk

The server currently uses a Toshiba MQ01ABD1 mechanical hard disk.

| Property | Value |
|---|---|
| Model | Toshiba MQ01ABD1 |
| Device | `/dev/sda` |
| Reported capacity | 931.5 GiB |
| Storage type | HDD |
| Rotational device | Yes |

### Partition Layout

The disk uses a GPT-style Linux partition layout with EFI boot, a separate boot partition, and LVM for the root filesystem.

| Partition / Volume | Size | Type / Purpose |
|---|---:|---|
| `/dev/sda1` | 1 GB | EFI system partition |
| `/dev/sda2` | 2 GB | `/boot` |
| `/dev/sda3` | 928.5 GB | LVM physical volume |
| `ubuntu--vg-ubuntu--lv` | 928.5 GB (reported by block device) | Root logical volume |

### Root Filesystem

The root filesystem is formatted as ext4 and mounted at `/`.

| Metric | Value |
|---|---:|
| Filesystem | `/dev/mapper/ubuntu--vg-ubuntu--lv` |
| Filesystem type | ext4 |
| Total size | 914 GB |
| Used | 13 GB |
| Available | 863 GB |
| Usage | 2% |

Values are those reported by `df -hT /` during inspection. Filesystem and block-device sizes may differ because of unit conversion and filesystem overhead.

## 3. Storage Upgrade Plan

An SSD upgrade is planned to improve operating-system responsiveness and disk I/O performance.

The existing HDD configuration should be preserved until an SSD migration has been planned, backed up, and verified.

After any storage upgrade, update this document with:

- New drive model and capacity
- Partition and LVM layout
- Filesystem configuration
- Migration or installation method
- Verified backup and restore status