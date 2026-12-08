# Recuperación de Arch Linux — caso real y runbook

[English](RECOVERY.en.md) · Español

## Incidente (2–7 de diciembre de 2026)

Una actualización se interrumpió durante la compilación DKMS de un controlador USB de pantalla (`msdisp/3.1.4`, con 16 trabajos simultáneos). Tras un apagado forzado, el equipo dejó de arrancar. La raíz estaba al 99 %, la partición EFI montada en /boot carecía de kernels e initramfs, y UEFI no tenía BootOrder. Los datos de /home seguían accesibles. No se ha demostrado la causa exacta del congelamiento.

Entorno: Arch Linux + Hyprland, ext4 sobre LVM, EFI FAT32 de 1 GiB, raíz de 50 GiB y /home independiente. Se recuperaron Zen y LTS sin formatear ni reinstalar, se liberaron 6,01 GiB de caché y se reparó VMware. En la actualización posterior se verificaron los nuevos kernels Zen 7.3.7-zen1-1-zen y LTS 6.18.67-1-lts, sus initramfs y módulos VMware. La exportación posterior confirma el arranque con Zen 7.3.7-zen1-1-zen, Hyprland 0.57.2, cero unidades fallidas y VMware instalado en DKMS para ambos kernels. El nuevo LTS aún no se ha probado mediante arranque tras esta actualización.

## 1. Diagnóstico y respaldo

Desde una ISO oficial de Arch (o Linux Live con herramientas equivalentes):

```bash
lsblk -f
sudo fdisk -l
sudo efibootmgr -v
sudo smartctl -a /dev/nvme0n1
sudo vgs
sudo lvs
```

Identifica los dispositivos reales; no copies nombres de disco a ciegas. Respalda datos irremplazables en almacenamiento externo verificado. Si hay errores físicos, prioriza una imagen con ddrescue antes de reparar. No ejecutes fsck sobre un sistema de archivos montado.

## 2. Rescate desde Live USB

Ejemplo para el esquema de este caso; sustituye dispositivos según tu fstab. Arranca el USB en modo UEFI.

```bash
sudo vgchange -ay
sudo mount /dev/mapper/ArchinstallVg-root /mnt
cat /mnt/etc/fstab
sudo mount /dev/nvme0n1p1 /mnt/boot
sudo arch-chroot /mnt
```

En Arch ISO, arch-chroot prepara los montajes virtuales. En otras distribuciones Live se requiere un chroot con /proc, /sys, /dev y /run montados correctamente y propagación rslave. No montes /boot/efi si fstab indica /boot.

```bash
df -h / /boot
tail -n 80 /var/log/pacman.log
paccache -d -k 2
# Solo tras revisar la simulación y conservar paquetes necesarios:
paccache -r -k 2
pacman -Qk linux-lts linux-zen mkinitcpio lvm2 grub
ls /usr/lib/modules
```

Si la transacción de paquetes quedó incompleta, sigue el procedimiento de ArchWiki para reinstalar los paquetes afectados y completar una actualización íntegra; no hagas actualizaciones parciales. En este caso la transacción había terminado y se interrumpieron los hooks posteriores.

## 3. Reconstrucción del arranque tradicional

Respalda /etc/mkinitcpio.conf y los presets. Con udev y LVM, verifica que block preceda a lvm2 y filesystems. No reemplaces indiscriminadamente otros hooks (por ejemplo, cifrado).

Para cada kernel, selecciona la versión exacta instalada en /usr/lib/modules; ejemplo histórico para LTS:

```bash
cp /usr/lib/modules/6.18.66-1-lts/vmlinuz /boot/vmlinuz-linux-lts
depmod -a 6.18.66-1-lts
mkinitcpio -k 6.18.66-1-lts -g /boot/initramfs-linux-lts.img -S autodetect
```

Repite con Zen y su versión instalada. La opción -S autodetect produce una imagen amplia; verifica espacio en /boot y mensajes de éxito. Las advertencias de firmware deben evaluarse según el hardware.

Restaurar presets tradicionales (ejemplo /etc/mkinitcpio.d/linux-zen.preset):

```bash
ALL_kver="/boot/vmlinuz-linux-zen"
PRESETS=('default')
default_image="/boot/initramfs-linux-zen.img"
default_options="-S autodetect"
```

Para LTS sustituye linux-zen por linux-lts. Conserva los .pacsave como evidencia. No mezcles UKI con entradas tradicionales sin revisar el diseño de arranque.

```bash
mkinitcpio -p linux-zen
mkinitcpio -p linux-lts
```

Si falta la entrada UEFI, y solo después de comprobar el montaje EFI y la configuración de Secure Boot:

```bash
grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB
# En este caso 10_linux estaba deshabilitado; habilitar solo si corresponde:
chmod +x /etc/grub.d/10_linux
grub-mkconfig -o /boot/grub/grub.cfg
grub-script-check /boot/grub/grub.cfg
efibootmgr -v
```

Comprueba los parámetros root= y las rutas de kernel/initramfs. Las entradas UKI antiguas de 40_custom pueden retirarse tras respaldar el archivo y verificar que sus imágenes no existen. No selecciones un kernel sin initramfs adecuado para LVM.

## 4. DKMS y VMware

El controlador msdisp no pertenecía a un paquete de Pacman. Eliminar únicamente su registro DKMS no evitó que volviera a registrarse durante la actualización. Si no necesitas ese hardware, conserva su fuente fuera de /usr/src. Ejecuta solo cuando Pacman haya terminado y tras comprobar el origen del módulo.

```bash
sudo mkdir -p /root/recovery-backup
sudo cp /var/lib/dkms/msdisp/3.1.4/build/make.log /root/recovery-backup/msdisp-update-error.log
sudo dkms remove msdisp/3.1.4 --all
sudo mv -n /usr/src/msdisp-3.1.4 /root/recovery-backup/msdisp-3.1.4-disabled
sudo dkms status
```

Verifica que el origen ya no exista y que el respaldo esté presente. Para limitar compilaciones, revisar soporte de framework.conf.d en la versión instalada:

```bash
sudo mkdir -p /etc/dkms/framework.conf.d
echo 'parallel_jobs=2' | sudo tee /etc/dkms/framework.conf.d/99-local.conf
```

VMware presentaba vmmon y vmnet ausentes. Con headers compatibles y código fuente propiedad del paquete, se registró y compiló mediante DKMS. Ejemplo con la versión instalada en este caso:

```bash
sudo dkms add -m vmware-workstation -v 26H1u1_25688693
sudo dkms build -m vmware-workstation -v 26H1u1_25688693 -k "$(uname -r)" -j 2
sudo dkms install -m vmware-workstation -v 26H1u1_25688693 -k "$(uname -r)"
sudo modprobe vmmon
sudo modprobe vmnet
# Con las VMs apagadas:
sudo systemctl restart vmware-networks.service
systemctl --failed
```

Repetir build/install con la versión exacta de LTS. No forzar una compilación fallida; revisar make.log. Verificar una VM real y sus redes.

## 5. Actualización controlada

Con respaldo externo, cargador conectado, suficiente espacio y aplicaciones pesadas cerradas:

```bash
df -h / /boot
findmnt /boot
sudo dkms status
sudo pacman -Syu
```

Si aparece unable to lock database, comprobar primero procesos Pacman/AUR/PackageKit y sudo fuser -v /var/lib/pacman/db.lck. Retirar db.lck únicamente si se confirma que ningún gestor está trabajando. No eliminar la base de datos. No interrumpir los hooks.

Antes de reiniciar, verificar que Pacman terminó, que cada vmlinuz coincide con el de la versión instalada (cmp), que lsinitcpio -a muestra la versión correspondiente y que contiene soporte para el almacenamiento raíz:

```bash
sudo lsinitcpio -a /boot/initramfs-linux-zen.img
sudo lsinitcpio -a /boot/initramfs-linux-lts.img
sudo dkms status
sudo grub-mkconfig -o /boot/grub/grub.cfg
sudo grub-script-check /boot/grub/grub.cfg
df -h / /boot
```

Si hay errores de arranque, no reiniciar hasta resolverlos. Tras reiniciar: uname -r, systemctl --failed, dkms status y prueba de Hyprland/VMware.

## 6. Vías alternativas

| Síntoma | Acción |
|---|---|
| Solo falla escritorio | TTY, journalctl y diagnóstico de Hyprland |
| Falla Zen | Seleccionar LTS en opciones avanzadas de GRUB |
| Falta initramfs | Live USB y mkinitcpio |
| EFI/GRUB ausente | Reparar desde chroot en UEFI |
| Transacción incompleta | Recuperar Pacman siguiendo ArchWiki |
| Corrupción ext4 | Verificación offline, respaldo previo |
| Fallo físico | Imagen de rescate y sustitución del disco |
| Sistema irrecuperable | Restaurar respaldo o reinstalación controlada |

## 7. Prevención y pendientes

- Mantener Zen y LTS; comprobar ambos después de actualizaciones importantes.
- Activar `sudo systemctl enable --now paccache.timer` (requiere pacman-contrib; conserva tres versiones por defecto).
- Consultar noticias de Arch antes de actualizar; controlar espacio y evitar acumulación de paquetes.
- Mantener Ventoy con ISO Arch y respaldo externo; un tar local de /boot no sustituye un respaldo de datos ni de módulos.
- El tercer kernel estándar quedó sin initramfs tradicional; la exportación posterior contiene un preset UKI activo, pero su imagen y arranque no se verificaron. No usar hasta comprobarlo o retirarlo con revisión de dependencias.
- El VG solo tenía 256 MiB libres; ampliar raíz o crear snapshots requiere planificación y respaldo. No reducir /home montado.
- Pendiente: probar el arranque del nuevo LTS, realizar una prueba real de VMware y determinar la causa original del congelamiento. El retiro de msdisp se verificó tras la actualización, no en una actualización posterior.

## Referencias

- [ArchWiki: Pacman](https://wiki.archlinux.org/title/Pacman)
- [ArchWiki: Chroot](https://wiki.archlinux.org/title/Chroot)
- [ArchWiki: Mkinitcpio](https://wiki.archlinux.org/title/Mkinitcpio)
- [ArchWiki: GRUB](https://wiki.archlinux.org/title/GRUB)
- [ArchWiki: LVM](https://wiki.archlinux.org/title/LVM)
- [ArchWiki: DKMS](https://wiki.archlinux.org/title/Dynamic_Kernel_Module_Support)
- [ArchWiki: VMware](https://wiki.archlinux.org/title/VMware)
- [Arch Linux news](https://archlinux.org/news/)

Caso documentado con identificadores personales omitidos. No es un instalador automático ni una garantía de recuperación.
