#!/usr/bin/env bash
# Usage: bash 03-collect.sh DNS-SERVER-IP
# Saves results to ~/results.txt, hiding MACs and the start of internal IPs
T=${1:?Usage: bash 03-collect.sh DNS-SERVER-IP}
cd "$(dirname "$0")" || exit 1
{
  echo "== Address";    ip -4 addr show eno1
  echo "== Route";      ip route get "$T"
  echo "== DNS";        resolvectl status | grep -i 'dns server'
  echo "== Public DNS"; nc -zv -w 5 1.1.1.1 53
  echo "== Netplan";    ls /etc/netplan
  echo "== Checks";     bash 02-check.sh "$T:53" "$T:445" "$T:389" "$T:88" "$T:3389"
} 2>&1 | sed -E 's/\b(172\.16|192\.168)\./INT./g; s/([0-9a-f]{2}:){5}[0-9a-f]{2}/MAC/g' | tee ~/results.txt
