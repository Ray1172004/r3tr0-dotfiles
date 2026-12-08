# Changelog

## 2026-12-07 — recovery and configuration refresh

- Updated Hyprlock and Hyprpaper wallpaper paths to the current export, with a placeholder username and no bundled image.
- Added the keyboard OSD stylesheet and optional Rofi language selector; preserved executable mode for the script.
- Compared previously published configurations against the export. Existing matching Hyprland Lua, Waybar styles, Kitty, Fastfetch, SwayNC and custom Rofi files were retained. Waybar config retains the existing trailing-comma cleanup.
- Added optional monitor and Zsh examples, selected desktop/system package lists, recovered boot and DKMS examples, and a read-only healthcheck.
- Confirmed the post-update Zen boot (7.3.7-zen1-1-zen), Hyprland 0.57.2, zero failed systemd units and VMware DKMS installed for Zen and LTS (6.18.67-1-lts) from the exported diagnostics.
- Excluded raw system identifiers, personal application inventories, old backup files, absolute symlinks and bundled third-party Rofi theme collections whose redistribution was not reviewed.
- Remaining: clean installation, CAVA configuration, new LTS boot, real VMware guest test, third kernel/old UKI cleanup and original freeze root cause. No automatic installation or on-device execution was performed.
