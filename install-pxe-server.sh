#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
PXE_DIR="${ROOT_DIR}/pxe"
INTERFACE="eno1"
SERVER_CIDR="192.168.0.247/20"

if [[ ${EUID} -ne 0 ]]; then
    echo "Run this installer as root:"
    echo "  sudo '${ROOT_DIR}/install-pxe-server.sh'"
    exit 1
fi

required_files=(
    "${PXE_DIR}/config/dnsmasq-pxe.conf"
    "${PXE_DIR}/config/nginx-pxe.conf"
    "${PXE_DIR}/http/boot.ipxe"
    "${PXE_DIR}/http/ubuntu-26.04.iso"
    "${PXE_DIR}/http/ubuntu/casper/vmlinuz"
    "${PXE_DIR}/http/ubuntu/casper/initrd"
    "${PXE_DIR}/tftp/undionly.kpxe"
    "${PXE_DIR}/tftp/bootx64.efi"
    "${PXE_DIR}/tftp/grubx64.efi"
    "${PXE_DIR}/tftp/grub/grub.cfg"
)

for file in "${required_files[@]}"; do
    if [[ ! -r "${file}" ]]; then
        echo "Missing required PXE file: ${file}" >&2
        exit 1
    fi
done

if ! ip link show "${INTERFACE}" >/dev/null 2>&1; then
    echo "Network interface ${INTERFACE} does not exist." >&2
    exit 1
fi

if ! ip -4 -o address show dev "${INTERFACE}" | grep -Fq "${SERVER_CIDR}"; then
    echo "${INTERFACE} must have the static address ${SERVER_CIDR}." >&2
    echo "Current addresses:" >&2
    ip -4 -o address show dev "${INTERFACE}" >&2 || true
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive

install -d -m 0755 \
    /etc/dnsmasq.d \
    /etc/nginx/sites-available \
    /etc/nginx/sites-enabled \
    /srv
ln -sfn "${PXE_DIR}" /srv/pxe

install -m 0644 \
    "${PXE_DIR}/config/dnsmasq-pxe.conf" \
    /etc/dnsmasq.d/pxe-server.conf

install -m 0644 \
    "${PXE_DIR}/config/nginx-pxe.conf" \
    /etc/nginx/sites-available/pxe-server

ln -sfn /etc/nginx/sites-available/pxe-server \
    /etc/nginx/sites-enabled/pxe-server

apt-get update
apt-get install -y dnsmasq nginx

dnsmasq --test
nginx -t

if ufw status 2>/dev/null | grep -q '^Status: active$'; then
    ufw allow in on "${INTERFACE}" to any port 67 proto udp comment "PXE DHCP"
    ufw allow in on "${INTERFACE}" to any port 69 proto udp comment "PXE TFTP"
    ufw allow in on "${INTERFACE}" to any port 8080 proto tcp comment "PXE HTTP"
fi

systemctl enable nginx dnsmasq
systemctl restart nginx
systemctl restart dnsmasq

curl --fail --silent --show-error \
    http://127.0.0.1:8080/boot.ipxe >/dev/null

echo
echo "PXE server is active."
echo "  Interface:    ${INTERFACE}"
echo "  Server:       192.168.0.247"
echo "  DHCP leases:  192.168.10.200 - 192.168.10.225"
echo "  HTTP:         http://192.168.0.247:8080/"
echo
echo "Boot the client from its wired-network UEFI/IPv4 or PXE option."
echo "Live logs: journalctl -fu dnsmasq"
