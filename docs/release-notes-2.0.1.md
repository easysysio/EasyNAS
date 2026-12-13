# EasyNAS 2.0.1

2.0.1 fixes the x86_64 installation image. Updating from 1.x, or new to
EasyNAS 2? Read the
[2.0.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.0.0)
too: everything in them applies to 2.0.1.

## Fixed

- **A new x86_64 installation had no network.** The 2.0.0 image left
  NetworkManager turned off, so the network card stayed down and the web
  interface could not be reached. It now starts on the first boot and gets an
  address by DHCP, as it already did on ARM64 and Raspberry Pi.

## If you installed 2.0.0 on x86_64

You don't need to install again. At the console, choose **Shell** in the menu,
sign in with the root password (menu option 10 sets one), and run:

```bash
systemctl enable --now --force NetworkManager
```

The address shows in the console menu once the network is up. Then update as
usual from the web interface.

## Changed

- The first-boot wizard on x86_64 no longer has a network page. To use a static
  address, set it on the **Network** page of the web interface.

The packages are otherwise the same as 2.0.0. The add-ons show up as updates
because they carry the new version number.
