#!/usr/bin/env bash
# ==============================================================================
# Clean Stock Ubuntu System Update Script
# ==============================================================================
set -e
export DEBIAN_FRONTEND=noninteractive

if [[ $EUID -ne 0 ]]; then
   echo "Error: Please run this script with sudo: sudo bash $0"
   exit 1
fi

echo "1/5 Updating APT package indices & upgrading all packages..."
apt-get update
apt-get -o APT::Get::Always-Include-Phased-Updates=true dist-upgrade -y
apt-get autoremove -y --purge
apt-get autoclean -y
apt-get clean -y
dpkg --configure -a
chmod 644 /var/lib/apt/lists/* 2>/dev/null || true
chown root:root /var/lib/apt/lists/* 2>/dev/null || true

echo "2/5 Refreshing Snap packages..."
snap refresh

echo "3/5 Cleaning old disabled Snap revisions..."
snap list --all | awk '/disabled/{print $1, $3}' | while read -r snapname revision; do
    if [[ -n "$snapname" && -n "$revision" ]]; then
        snap remove "$snapname" --revision="$revision" || true
    fi
done

echo "4/5 Refreshing hardware firmware (fwupd)..."
fwupdmgr refresh --force 2>/dev/null || true
fwupdmgr update -y 2>/dev/null || true

echo "5/5 Syncing GRUB bootloader..."
if [[ -f /etc/default/grub ]]; then
    update-grub 2>/dev/null || true
fi

echo "✓ Complete stock system update finished!"
