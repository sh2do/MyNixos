#!/bin/sh
# Shared autostart for qtile and mango. $1 = compositor name.
# Give portals, systemd-less dbus services and user apps the Wayland env.
dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE DISPLAY 2>/dev/null

# Audio: OpenRC user services (rc-update --user) normally start pipewire at
# login; start it here only if they didn't.
pgrep -x -u "$(id -u)" pipewire >/dev/null || gentoo-pipewire-launcher restart &

pgrep -x mako >/dev/null || mako &
# Lock after 10 min idle, screen off after 15, lock before sleep.
pgrep -x swayidle >/dev/null || swayidle -w \
  timeout 600 'swaylock -f -c 000000' \
  before-sleep 'swaylock -f -c 000000' &

# mango has no bar of its own; qtile draws its own.
[ "$1" = mango ] && { pgrep -x waybar >/dev/null || waybar & }
[ -f ~/.config/wallpaper ] && swaybg -m fill -i "$(cat ~/.config/wallpaper)" &
wait
