# EasyNAS 2.0.1

## Fixed

- **A new x86_64 installation had no network.** If you installed 2.0.0 on x86_64, run `systemctl enable --now --force NetworkManager` from the console shell, then update.

## Changed

- **The x86_64 first-boot wizard has no network page:** set a static address on the Network page instead.
