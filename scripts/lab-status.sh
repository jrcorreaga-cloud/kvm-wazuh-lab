#!/usr/bin/env bash
set -euo pipefail

NET_NAME="${LAB_NET_NAME:-red-ciberlab}"
BRIDGE="${LAB_BRIDGE:-virbr1}"

echo "=== VMs registradas (libvirt) ==="
if command -v virsh >/dev/null 2>&1; then
  virsh -c qemu:///system list --all
else
  echo "virsh no está instalado."
fi

echo ""
echo "=== Concesiones DHCP en ${NET_NAME} ==="
if command -v virsh >/dev/null 2>&1; then
  virsh -c qemu:///system net-dhcp-leases "${NET_NAME}" || true
fi

echo ""
echo "=== Interfaz puente ${BRIDGE} ==="
ip -brief addr show "${BRIDGE}" 2>/dev/null || echo "${BRIDGE} no está activa."

echo ""
echo "=== Contenedores Wazuh SIEM ==="
if command -v docker >/dev/null 2>&1; then
  docker ps -a --filter "name=wazuh" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
else
  echo "docker no está instalado."
fi
