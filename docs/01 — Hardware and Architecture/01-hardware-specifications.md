
# Hardware Specifications

## Overview

The home server is built from an Acer Aspire ES1-523 laptop. The laptop is repurposed as a self-hosted server running Ubuntu Server.

| Component | Specification |
|---|---|
| Manufacturer | Acer |
| Model | Aspire ES1-523 |
| Hardware SKU | Aspire ES1-523_108A_V1.04 |
| Hardware revision | V1.04 |
| CPU | AMD E1-7010 APU with AMD Radeon R2 Graphics |
| CPU architecture | x86-64 |
| CPU cores | 2 |
| CPU threads | 2 |
| Maximum CPU frequency | 1.5 GHz |
| Integrated graphics | AMD Radeon R2 Graphics |
| Installed memory | 4 GB DDR3 |
| Primary storage | Toshiba MQ01ABD1 HDD |
| Storage capacity | 931.5 GiB (reported by Linux) |
| Operating system | Ubuntu Server 26.04.1 LTS |
| Kernel | Linux 7.0.0-44-generic |

## Processor

The server uses an AMD E1-7010 APU with integrated AMD Radeon R2 Graphics.

| Property | Value |
|---|---|
| Processor | AMD E1-7010 |
| Architecture | x86-64 |
| Cores | 2 |
| Threads | 2 |
| Minimum frequency | 1.0 GHz |
| Maximum frequency | 1.5 GHz |
| Virtualization | AMD-V |

## Operating System

| Property | Value |
|---|---|
| Distribution | Ubuntu Server |
| Version | 26.04.1 LTS |
| Kernel | 7.0.0-44-generic |
| Architecture | x86-64 |

## Hardware Identification

The server's hardware identity information, collected using `hostnamectl`:

| Property | Value |
|---|---|
| Hostname | `rabi-server` |
| Manufacturer | Acer |
| Product | Aspire ES1-523 |
| Hardware SKU | Aspire ES1-523_108A_V1.04 |
| Hardware Version | V1.04 |
| Firmware Version | V1.04 |
| Firmware Date | 2017-07-05 |
| Hardware Serial Number | `NXGKYSI001730016503400` |
| Product UUID | `b7799d86-ea6d-e711-80fe-9829a63533ce` |
| Machine ID | `9039bca2530444c5ae91b32b405d7297` |


> Do not publish hardware serial numbers, machine IDs, product UUIDs, or other unique device identifiers in this repository.

## Notes

This hardware is an entry-level laptop platform. Its limited CPU and memory resources should be considered when planning additional services and containers.

See [RAM and Storage Configuration](./02-ram-and-storage.md) for memory and disk details.
