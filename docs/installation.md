# Installation

<!-- The versions and links under "1. Download" change with every stable release. -->

## 1. Download

The current release is **EasyNAS 2.3.1**
([what's new](https://github.com/easysysio/EasyNAS/releases/tag/v2.3.1)).

| Platform | Image | Checksum |
|---|---|---|
| x86_64 PC | [EasyNAS.x86_64-2.3.1.install.iso](https://repo.easysys.io/easynas/stable/ISO/EasyNAS.x86_64-2.3.1.install.iso) | [sha256](https://repo.easysys.io/easynas/stable/ISO/EasyNAS.x86_64-2.3.1.install.iso.sha256) |
| Raspberry Pi | [EasyNAS-RPi.aarch64-2.3.1.raw.xz](https://repo.easysys.io/easynas/stable/RAW/EasyNAS-RPi.aarch64-2.3.1.raw.xz) | [sha256](https://repo.easysys.io/easynas/stable/RAW/EasyNAS-RPi.aarch64-2.3.1.raw.xz.sha256) |
| Generic ARM64 (UEFI) — installer | [EasyNAS.aarch64-2.3.1.install.iso](https://repo.easysys.io/easynas/stable/ISO/EasyNAS.aarch64-2.3.1.install.iso) | [sha256](https://repo.easysys.io/easynas/stable/ISO/EasyNAS.aarch64-2.3.1.install.iso.sha256) |
| Generic ARM64 (UEFI) — flash | [EasyNAS.aarch64-2.3.1.raw.xz](https://repo.easysys.io/easynas/stable/RAW/EasyNAS.aarch64-2.3.1.raw.xz) | [sha256](https://repo.easysys.io/easynas/stable/RAW/EasyNAS.aarch64-2.3.1.raw.xz.sha256) |

To check a download, put its `.sha256` file in the same folder and run
`sha256sum -c <file>.sha256`. Other versions are in the
[download folders](https://repo.easysys.io/easynas/).

## 2. Install

=== "x86_64 PC"

    1. Write the ISO to a USB stick (e.g. with [balenaEtcher](https://etcher.balena.io/) or `dd`).
    2. Boot the target machine from the stick, in UEFI (Secure Boot on or off) or legacy BIOS mode.
    3. Choose **Install EasyNAS** — this **erases the system disk** and performs a full,
       unattended installation.
    4. Remove the stick when the machine reboots.

    !!! warning
        A full installation wipes everything on the system disk, **including previous
        EasyNAS settings**.

=== "Raspberry Pi"

    1. Decompress and flash the raw image to an SD card or USB/NVMe disk:
       ```bash
       xz -d EasyNAS-RPi.aarch64-<version>.raw.xz
       sudo dd if=EasyNAS-RPi.aarch64-<version>.raw of=/dev/sdX bs=4M status=progress
       ```
       Pi 4/400/5 boot directly from USB disks (and Pi 5 from NVMe) — flashing the image
       straight onto the disk *is* the installation.
    2. Insert and power on. First boot expands the filesystem to the medium automatically.

    !!! note "Compute Modules (eMMC)"
        On a CM4/CM5, expose the onboard eMMC to your PC with
        [`rpiboot`/usbboot](https://github.com/raspberrypi/usbboot) and flash the same raw
        image directly to it.

=== "Generic ARM64 board"

    One-time board preparation first: install UEFI firmware (e.g. **EDK2 for RK3588**) to
    the board's SPI flash, per your board's documentation. Then choose one of two paths:

    **Flash (removable media, or eMMC/NVMe reachable from a PC):**
    write the raw image to the boot medium exactly as in the Raspberry Pi instructions,
    insert, boot.

    **Installer (onboard eMMC/NVMe you cannot flash externally):**

    1. Write `EasyNAS.aarch64-<version>.install.iso` to a USB stick.
    2. Boot the board from the stick.
    3. Choose **Install EasyNAS** and select the internal disk (eMMC/NVMe) as the target —
       this erases it and installs, just like the x86 flow.
    4. Remove the stick when the board reboots.

## 3. First boot

On first boot EasyNAS generates its own SSL certificate and seeds its configuration, then
shows the **console menu** with the address of the web UI:

```
Browse to https://<ip-address>:1443 to configure EasyNAS
```

Continue with [Getting started](getting-started.md).

## Install vs. recover

<!-- TODO: document the recovery boot option once it ships; see the design notes -->

EasyNAS keeps your settings on a dedicated partition, separate from the operating system.
A **full installation** recreates everything, settings included. A future **recover**
option will reinstall only the OS and preserve settings.
