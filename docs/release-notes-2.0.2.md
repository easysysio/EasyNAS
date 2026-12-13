# EasyNAS 2.0.2

2.0.2 fixes the Network page, which would not let you set a static address.
Updating from 1.x, or new to EasyNAS 2? Read the
[2.0.0 release notes](https://github.com/easysysio/EasyNAS/releases/tag/v2.0.0)
too: everything in them applies to 2.0.2.

## Fixed

- **Network page: changing from DHCP to a static address.** The address fields
  stayed locked after choosing **Static**, so there was nothing to fill in.
- A network with the mask 255.255.255.248 was shown as 255.255.0.0, and that mask
  could not be chosen correctly.
- Masks larger than 255.255.0.0, such as 255.0.0.0, were missing from the list.
- On an interface without a gateway, saving a static address failed unless the
  `--` in the gateway field was deleted first.
- **Reset** now locks or unlocks the fields to match the connection type.

## After changing the address

The NAS moves to the new address as soon as you save, so the page you are on
stops answering. Open the web interface at the new address.

The add-ons are the same as in 2.0.1. They show up as updates because they carry
the new version number.
