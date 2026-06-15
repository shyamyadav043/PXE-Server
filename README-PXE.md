# Ubuntu 26.04 PXE server

This workspace is prepared for the current host network:

- PXE interface: `eno1`
- Server address: `192.168.0.247/20`
- DHCP range: `192.168.10.200` through `192.168.10.225`
- Gateway: `192.168.0.50`
- DNS: `192.168.0.20`
- HTTP port: `8080`
- ISO: `ubuntu-26.04.iso`

The server supports x86-64 UEFI clients through signed Ubuntu shim/GRUB and
legacy BIOS clients through iPXE.

## Enable the server

Run from a normal terminal:

```bash
cd "/windows/PXE Server"
sudo ./install-pxe-server.sh
```

The script installs the `dnsmasq` service package, enables DHCP/TFTP and nginx,
opens the required UFW ports when UFW is active, and starts both services.

## Boot a client

1. Connect the client and this server to the same wired Ethernet network.
2. Ensure there is no other DHCP server on that network.
3. In client firmware, enable PXE or Network Stack and select UEFI IPv4 boot.
4. Choose `Ubuntu 26.04 - Try or Install`.

For a direct Ethernet cable, the same settings work; the client does not need
Internet access to download the ISO from this server.

The boot menu uses `iso-url=` instead of the ambiguous `url=` kernel parameter.
This prevents cloud-init from downloading the ISO a second time as cloud
configuration and stalling at `cloud-init-local.service`.

## Check operation

```bash
systemctl status dnsmasq nginx
journalctl -fu dnsmasq
curl -I http://192.168.0.247:8080/ubuntu-26.04.iso
```

Stop DHCP when it is not needed:

```bash
sudo systemctl stop dnsmasq
```

Start it again:

```bash
sudo systemctl start dnsmasq
```

Do not run this DHCP service on a LAN that already has another DHCP server.
