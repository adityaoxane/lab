#!/usr/bin/env bash
# Downloads the official REMnux disk, checks its hash and creates the VM.
# Uses the default NAT network for the build only. Safe to re-run: the download resumes.
set -euo pipefail
export LC_ALL=C

VM=remnux
REL=202610b
FILE=remnux-noble-amd64-proxmox.qcow2
URL="https://download.remnux.org/$REL/$FILE"
SHA=9ef87306cd9b982de9109d08627040a15b2eb9d75040c9ceeffabce1a0004568
DL="$HOME/images"
DISK="/var/lib/libvirt/images/$VM.qcow2"
V="sudo virsh -c qemu:///system"

if $V dominfo "$VM" >/dev/null 2>&1; then
  echo "VM '$VM' already exists. Nothing to do."; exit 0
fi

INFO=$($V net-info default)
if ! grep -Eq '^Active:[[:space:]]+yes' <<<"$INFO"; then $V net-start default; fi

mkdir -p "$DL"
check() { echo "$SHA  $DL/$FILE" | sha256sum -c --status; }

echo "== Download (about 8 GB)"
if [ -f "$DL/$FILE" ] && check; then
  echo "Already downloaded"
else
  curl -fL --retry 5 -C - -o "$DL/$FILE" "$URL"
  echo "== Checking hash"
  if ! check; then
    echo "HASH MISMATCH. Do not use this file. Delete $DL/$FILE and try again."; exit 1
  fi
fi
echo "Hash OK"

echo "== Creating VM"
if sudo test -e "$DISK"; then
  echo "$DISK already exists without a VM. Move it away first."; exit 1
fi
sudo cp --sparse=always "$DL/$FILE" "$DISK"

# VNC on localhost instead of SPICE: no clipboard or USB redirection to the host
sudo virt-install --connect qemu:///system \
  --name "$VM" --memory 4096 --vcpus 2 \
  --import --osinfo linux2022 \
  --controller type=scsi,model=virtio-scsi \
  --disk path="$DISK",format=qcow2,bus=scsi,discard=unmap \
  --network network=default,model=virtio \
  --graphics vnc,listen=127.0.0.1 --video vga \
  --channel none --sound none \
  --noautoconsole

echo
$V list --all
echo "Done. Open Virtual Machine Manager and double-click '$VM'."
