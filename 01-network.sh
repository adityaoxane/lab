#!/usr/bin/env bash
# Creates the isolated lab network. Safe to run more than once.
# No <forward> = no route out. No <ip> = host has no address on it.
set -euo pipefail
export LC_ALL=C

NET=lab-isolated
BR=virbr-lab
V="sudo virsh -c qemu:///system"

if $V net-info "$NET" >/dev/null 2>&1; then
  echo "$NET already exists, not redefining it"
else
  XML=$(mktemp)
  trap 'rm -f "$XML"' EXIT
  cat > "$XML" <<EOF
<network>
  <name>$NET</name>
  <bridge name='$BR' stp='on' delay='0'/>
</network>
EOF
  chmod 644 "$XML"
  $V net-define "$XML"
fi

INFO=$($V net-info "$NET")
if ! grep -Eq '^Active:[[:space:]]+yes' <<<"$INFO"; then
  $V net-start "$NET"
fi
$V net-autostart "$NET"

echo
$V net-list --all
echo "Done. Now run: bash 02-check.sh"
