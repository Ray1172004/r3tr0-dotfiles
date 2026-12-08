#!/usr/bin/env bash
# Read-only checks; no package installation, rebuild or reboot.
set -u
printf '\n== Kernel ==\n'
uname -r
printf '\n== Storage ==\n'
df -h / /home /boot
findmnt /boot
printf '\n== Failed system units ==\n'
systemctl --failed --no-pager
printf '\n== DKMS ==\n'
if command -v dkms >/dev/null; then dkms status; fi
printf '\n== Installed kernels ==\n'
pacman -Q linux-zen linux-lts
printf '\n== Cache timer ==\n'
systemctl is-enabled paccache.timer
systemctl is-active paccache.timer
printf '\n== Boot images (root access may be needed) ==\n'
for k in linux-zen linux-lts; do
    if [[ -r "/boot/initramfs-$k.img" ]]; then
        lsinitcpio -a "/boot/initramfs-$k.img" | sed -n '1,8p'
    else
        printf 'Image unreadable or missing: %s\n' "$k"
    fi
done
