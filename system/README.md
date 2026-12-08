# Configuración del sistema / System configuration

Ejemplos seleccionados de la exportación del 7 de diciembre de 2026, **no un instalador**. Revisar y fusionar manualmente, con respaldo y acceso a un Live USB. No copiar estos archivos sobre /etc sin comprobar el esquema del equipo.

Selected examples from the December 7, 2026 export, **not an installer**. Review and merge manually, with backups and live recovery media. Never overwrite /etc blindly.

| Directory | Purpose |
|---|---|
| grub/ | Menu timeout and traditional GRUB settings |
| mkinitcpio/ | Actual active LVM hooks and Zen/LTS presets |
| dkms/ | Two-job compilation limit |
| pacman/ | Selected package manager settings |
| storage/ | Redacted fstab layout (placeholders must be replaced) |

The standard Linux kernel's exported preset still targets UKI. It and the obsolete UKI menu entries are deliberately not distributed as active examples. No disk UUIDs, private keys, raw logs, machine inventory or mirror preferences are included. The broad initramfs images use additional space on /boot.

See [ES recovery](../docs/RECOVERY.es.md) / [EN recovery](../docs/RECOVERY.en.md).
