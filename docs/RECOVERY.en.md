# Arch Linux recovery — incident report and runbook

English · [Español](RECOVERY.es.md)

## Incident (December 2–7, 2026)

An update stopped during the DKMS build of the msdisp/3.1.4 USB display driver (16 parallel jobs). A forced shutdown left the machine unable to boot. Root was 99% full, the EFI partition mounted at /boot lacked kernel/initramfs images, and UEFI had no BootOrder. Personal files remained accessible. The exact cause of the freeze remains unconfirmed.

Environment: Arch Linux + Hyprland, ext4 on LVM, 1 GiB FAT32 EFI partition, 50 GiB root and separate /home. Zen and LTS boot were recovered without formatting or reinstalling; 6.01 GiB of package cache was reclaimed and VMware modules rebuilt. A later update produced verified Zen 7.3.7-zen1-1-zen and LTS 6.18.67-1-lts images and installed VMware modules for both. The subsequent export confirms boot on Zen 7.3.7-zen1-1-zen, Hyprland 0.57.2, zero failed systemd units and VMware DKMS installed for both kernels. Booting the newly updated LTS remains untested.

## Diagnosis and recovery

Back up irreplaceable data to verified external storage. If hardware is failing, prioritize imaging with ddrescue. Never run fsck on a mounted filesystem.

```bash
lsblk -f
sudo fdisk -l
sudo efibootmgr -v
sudo smartctl -a /dev/nvme0n1
sudo vgs
sudo lvs
```

Boot an Arch ISO in UEFI mode. The following mount layout is specific to this case; verify your own devices and fstab first.

```bash
sudo vgchange -ay
sudo mount /dev/mapper/ArchinstallVg-root /mnt
cat /mnt/etc/fstab
sudo mount /dev/nvme0n1p1 /mnt/boot
sudo arch-chroot /mnt
df -h / /boot
tail -n 80 /var/log/pacman.log
paccache -d -k 2
# After reviewing the dry run and preserving recovery packages:
paccache -r -k 2
pacman -Qk linux-lts linux-zen mkinitcpio lvm2 grub
ls /usr/lib/modules
```

Other live distributions require correct bind mounts and chroot preparation. If package transactions were interrupted, follow the ArchWiki recovery procedure and avoid partial upgrades. In this case the transaction completed but post-transaction hooks were interrupted.

## Rebuild traditional boot images

Back up mkinitcpio configuration. With udev-based LVM boot, ensure block precedes lvm2 and filesystems; preserve any encryption or hardware-specific hooks. Example using the original recovered LTS version (substitute the actual installed version):

```bash
cp /usr/lib/modules/6.18.66-1-lts/vmlinuz /boot/vmlinuz-linux-lts
depmod -a 6.18.66-1-lts
mkinitcpio -k 6.18.66-1-lts -g /boot/initramfs-linux-lts.img -S autodetect
```

Repeat for Zen. Check free space and successful image generation. Skipping autodetect creates a broader image. Evaluate firmware warnings against your hardware.

Example /etc/mkinitcpio.d/linux-zen.preset:

```bash
ALL_kver="/boot/vmlinuz-linux-zen"
PRESETS=('default')
default_image="/boot/initramfs-linux-zen.img"
default_options="-S autodetect"
```

Create the corresponding LTS preset using linux-lts. Preserve old .pacsave files. Validate each with mkinitcpio -p linux-zen and mkinitcpio -p linux-lts.

If UEFI registration is missing, verify the EFI mount and Secure Boot setup before repairing GRUB:

```bash
grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB
# 10_linux lacked execute permission in this case; only enable if appropriate:
chmod +x /etc/grub.d/10_linux
grub-mkconfig -o /boot/grub/grub.cfg
grub-script-check /boot/grub/grub.cfg
efibootmgr -v
```

Verify root= and initramfs paths. Old UKI entries in 40_custom should only be removed after backing up that file and verifying their targets are absent. Never select an incomplete kernel entry.

## DKMS and VMware

The manually installed msdisp driver was not owned by Pacman. Removing its DKMS registration alone did not prevent automatic rediscovery. If the hardware is no longer required, move its source outside /usr/src after backing it up. Run only after Pacman has finished:

```bash
sudo mkdir -p /root/recovery-backup
sudo cp /var/lib/dkms/msdisp/3.1.4/build/make.log /root/recovery-backup/msdisp-update-error.log
sudo dkms remove msdisp/3.1.4 --all
sudo mv -n /usr/src/msdisp-3.1.4 /root/recovery-backup/msdisp-3.1.4-disabled
sudo dkms status
```

Verify that the source is absent from /usr/src and the backup exists. Limit compilation to two jobs using a supported DKMS configuration drop-in:

```bash
sudo mkdir -p /etc/dkms/framework.conf.d
echo 'parallel_jobs=2' | sudo tee /etc/dkms/framework.conf.d/99-local.conf
```

VMware's vmmon and vmnet were missing. With matching kernel headers and package-owned sources, the following commands rebuilt them for the active kernel (version is specific to this case):

```bash
sudo dkms add -m vmware-workstation -v 26H1u1_25688693
sudo dkms build -m vmware-workstation -v 26H1u1_25688693 -k "$(uname -r)" -j 2
sudo dkms install -m vmware-workstation -v 26H1u1_25688693 -k "$(uname -r)"
sudo modprobe vmmon
sudo modprobe vmnet
# Shut down VMs before restarting networking:
sudo systemctl restart vmware-networks.service
systemctl --failed
```

Repeat build/install for the installed LTS version. Inspect make.log if compilation fails. Test an actual VM and its network.

## Controlled updates

Back up important files, connect power, close heavy applications and check free space and /boot mount. Review Arch news, then run sudo pacman -Syu. If unable to lock database occurs, check package manager processes and fuser on /var/lib/pacman/db.lck; remove only a confirmed stale lock. Never delete the database or interrupt hooks.

Before reboot, ensure the update completed, compare each /boot/vmlinuz file with its installed module-directory counterpart using cmp, and inspect image versions and storage support:

```bash
sudo lsinitcpio -a /boot/initramfs-linux-zen.img
sudo lsinitcpio -a /boot/initramfs-linux-lts.img
sudo dkms status
sudo grub-mkconfig -o /boot/grub/grub.cfg
sudo grub-script-check /boot/grub/grub.cfg
df -h / /boot
```

Resolve any boot-related failures before rebooting. Afterwards check uname -r, systemctl --failed, dkms status, Hyprland and VMware.

## Alternative recovery paths

| Symptom | Path |
|---|---|
| Desktop only fails | TTY and journalctl |
| Zen fails | Select LTS from GRUB advanced options |
| Missing initramfs | Live USB and mkinitcpio |
| Missing EFI/GRUB | UEFI chroot repair |
| Interrupted transaction | ArchWiki Pacman recovery |
| ext4 corruption | Offline checks after backup |
| Physical disk failure | Rescue image and disk replacement |
| Unrecoverable system | Restore backup or controlled reinstall |

## Prevention and remaining work

Keep Zen and LTS, enable weekly paccache.timer (pacman-contrib, keeps three versions by default), monitor free space, review Arch news, and maintain an external backup and recovery ISO. A local boot archive is not a complete system backup. The third standard kernel had no traditional initramfs. The latest export contains an active UKI preset, but its image and boot are unverified; repair or remove it after checking dependencies. LVM had only 256 MiB unallocated; resizing and snapshots require planning and backups. Do not shrink mounted /home.

Booting the newly updated LTS, a real VMware guest test and the root cause of the original freeze remain unconfirmed. Removal of msdisp was verified after the update but not yet across another update.

## References

[Pacman](https://wiki.archlinux.org/title/Pacman) · [Chroot](https://wiki.archlinux.org/title/Chroot) · [Mkinitcpio](https://wiki.archlinux.org/title/Mkinitcpio) · [GRUB](https://wiki.archlinux.org/title/GRUB) · [LVM](https://wiki.archlinux.org/title/LVM) · [DKMS](https://wiki.archlinux.org/title/Dynamic_Kernel_Module_Support) · [VMware](https://wiki.archlinux.org/title/VMware) · [Arch news](https://archlinux.org/news/)

Personal identifiers omitted. This is a case-specific runbook, not a tested automatic installer.
