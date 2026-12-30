#!/usr/bin/env bash
# Checks the host. Changes nothing.
# Usage: bash 02-check.sh [IP:PORT ...]
# Pass internal addresses that must NOT be reachable. Type them, do not save them here.
set -uo pipefail
export LC_ALL=C

NET=lab-isolated
BR=virbr-lab
V="sudo virsh -c qemu:///system"
FAILS=0
is_active() { local i; i=$($V net-info "$1" 2>/dev/null) || return 1; grep -Eq '^Active:[[:space:]]+yes' <<<"$i"; }
ok()   { echo "[ OK ] $*"; }
bad()  { echo "[FAIL] $*"; FAILS=$((FAILS+1)); }
info() { echo "[INFO] $*"; }

echo "== Host =="
if [ -e /dev/kvm ]; then ok "/dev/kvm present"; else bad "/dev/kvm missing: enable VT-x/AMD-V in BIOS"; fi
if $V list --all >/dev/null 2>&1; then ok "libvirt answers"; else bad "cannot connect to libvirt"; fi
if grep -qw libvirt <<<"$(id -nG)"; then ok "user is in libvirt group"; else bad "user not in libvirt group (add, then log in again)"; fi
info "RAM: $(free -h | awk '/^Mem:/{print $2" total, "$7" available"}')"
info "Disk free on /var/lib/libvirt: $(df -h /var/lib/libvirt 2>/dev/null | awk 'NR==2{print $4}')"

echo "== Lab network =="
if XML=$($V net-dumpxml "$NET" 2>/dev/null); then
  ok "$NET exists"
  if grep -q '<forward' <<<"$XML"; then bad "$NET has a <forward> element"; else ok "no route out"; fi
  if grep -q '<ip' <<<"$XML"; then bad "$NET gives the host an IP"; else ok "no host IP defined"; fi
  if is_active "$NET"; then ok "active"; else bad "not active"; fi
  if ip link show "$BR" >/dev/null 2>&1; then
    A=$(ip -o addr show dev "$BR" | awk '{print $4}' | xargs)
    if [ -z "$A" ]; then ok "$BR has no IPv4/IPv6 address"; else bad "$BR has address: $A"; fi
  else
    bad "$BR interface missing"
  fi
else
  bad "$NET not found: run 01-network.sh"
fi

if is_active default; then
  info "default NAT network is ON (needed to build VMs, turn off before any sample)"
else
  info "default NAT network is off"
fi

echo "== Internet =="
if curl -fsS -m 10 -o /dev/null https://github.com; then ok "HTTPS works"; else bad "no HTTPS to github.com"; fi

echo "== Lateral access =="
if [ $# -eq 0 ]; then
  info "skipped: no IP:PORT given"
fi
for T in "$@"; do
  H=${T%:*}; P=${T##*:}
  if [ "$H" = "$T" ] || ! [[ $P =~ ^[0-9]+$ ]]; then bad "$T is not IP:PORT"; continue; fi
  OUT=$(timeout 5 bash -c 'exec 3<>"/dev/tcp/$0/$1"' "$H" "$P" 2>&1); RC=$?
  if [ $RC -eq 0 ]; then bad "$T is REACHABLE"
  elif [ $RC -eq 124 ]; then ok "$T timed out (blocked, or host is down)"
  elif grep -qi 'refused' <<<"$OUT"; then bad "$T refused: something answered, so check the firewall"
  else ok "$T unreachable"
  fi
done

echo
if [ $FAILS -eq 0 ]; then echo "RESULT: no failures"; else echo "RESULT: $FAILS failure(s)"; exit 1; fi
