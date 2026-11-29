#!/bin/sh
# Shared autostart for qtile and mango. $1 = compositor name.
# Give portals, systemd-less dbus services and user apps the Wayland env.
dbus-update-activation-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE DISPLAY 2>/dev/null

# Audio: OpenRC user services (rc-update --user) normally start pipewire at
# login; start it here only if they didn't.
pgrep -x -u "$(id -u)" pipewire >/dev/null || gentoo-pipewire-launcher restart &

# Wallpaper and colours: awww shows the picture, forge-wall recolours from it
# (or from the profile's seed) and rotates every 45 min. FORGE_PROFILE (set by
# wayland-session) picks the rotation and palette: qtile violet, mango Forge.
pgrep -x -u "$(id -u)" awww-daemon >/dev/null || awww-daemon &
for _ in $(seq 50); do awww query >/dev/null 2>&1 && break; sleep 0.1; done
forge-wall restore
pgrep -f -u "$(id -u)" 'forge-wall rotate' >/dev/null || forge-wall rotate &

# Notifications: qtile's bar is its own notification server (widget.Notify),
# so mako only runs under mango.
if [ "$1" != qtile ]; then
  pgrep -x mako >/dev/null || mako &
fi
# Lock after 10 min idle, and before sleep.
pgrep -x swayidle >/dev/null || swayidle -w \
  timeout 600 'swaylock -f -c 000000' \
  before-sleep 'swaylock -f -c 000000' &

# Forge shell (Quickshell): desktop widgets and the music card in both sessions,
# plus the bar in mango (qtile draws its own). It follows ~/.cache/forge/colors.json live.
pgrep -f -u "$(id -u)" 'qs -c forge' >/dev/null || qs -c forge >"$HOME/.local/state/forge-shell.log" 2>&1 &
wait
