#!/bin/sh
# Shared autostart for qtile and mango. $1 = compositor name.
# Give portals, systemd-less dbus services and user apps the Wayland env.
dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE DISPLAY 2>/dev/null

# Audio: OpenRC user services (rc-update --user) normally start pipewire at
# login; start it here only if they didn't.
pgrep -x -u "$(id -u)" pipewire >/dev/null || gentoo-pipewire-launcher restart &

# Wallpaper and colours: awww shows the picture, forge-wall recolours from it
# (or from the ember seed) and rotates every 45 min.
pgrep -x -u "$(id -u)" awww-daemon >/dev/null || awww-daemon &
for _ in $(seq 50); do awww query >/dev/null 2>&1 && break; sleep 0.1; done
forge-wall restore
pgrep -f -u "$(id -u)" 'forge-wall rotate' >/dev/null || forge-wall rotate &

pgrep -x mako >/dev/null || mako &
# Lock after 10 min idle, and before sleep.
pgrep -x swayidle >/dev/null || swayidle -w \
  timeout 600 'swaylock -f -c 000000' \
  before-sleep 'swaylock -f -c 000000' &

# Bars: qtile draws its own; mango's (rs-yambar) is started by forge-desk from its config.
wait
