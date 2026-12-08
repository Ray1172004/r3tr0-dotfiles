#!/usr/bin/env bash

choice=$(printf '🇺🇸 English (US)\n🇪🇸 Español (Latam)\n' |
    rofi -dmenu \
         -p "Keyboard" \
         -theme "$HOME/.config/rofi/ray-dark.rasi")

case "$choice" in
    *"English"*)
        hyprctl switchxkblayout all 0
        ;;
    *"Español"*)
        hyprctl switchxkblayout all 1
        ;;
esac
