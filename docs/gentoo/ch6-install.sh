#!/usr/bin/env bash
# Guide chapter 6, unattended: NVIDIA driver, GURU, qtile, mangowm, foot.
# Run inside Gentoo:  sudo bash /path/to/ch6-install.sh
# Safe to re-run: every step skips what's already done.
# Stops at the first error; the log is /root/ch6-install.log.
set -Eeo pipefail
exec > >(tee -a /root/ch6-install.log) 2>&1
step() { printf '\n===== [%(%H:%M)T] %s =====\n' -1 "$*"; }
trap 'echo "!!! FAILED at line $LINENO: $BASH_COMMAND"; echo "!!! Boot NixOS and tell Claude: check /root/ch6-install.log (copy it to /home/Zaion first)."' ERR

step "checks"
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
grep -qi '^NAME=.\?gentoo' /etc/os-release || { echo "run this inside Gentoo"; exit 1; }
ping -c 1 -W 5 gentoo.org >/dev/null || { echo "no network: connect with nmtui first"; exit 1; }

step "6.1 NVIDIA driver"
mkdir -p /etc/portage/package.use /etc/portage/package.license
# dist-kernel: build against gentoo-kernel-bin and rebuild on every kernel update.
echo 'x11-drivers/nvidia-drivers dist-kernel' > /etc/portage/package.use/nvidia
echo 'x11-drivers/nvidia-drivers NVIDIA-2025' > /etc/portage/package.license/nvidia
emerge --noreplace x11-drivers/nvidia-drivers

step "6.2 GURU overlay"
emerge --noreplace app-eselect/eselect-repository dev-vcs/git
eselect repository list -i | grep -qw guru || eselect repository enable guru
emaint sync -r guru
ls /var/db/repos/guru/gui-wm/mangowm

step "6.3 testing keywords for mangowm"
mkdir -p /etc/portage/package.accept_keywords
printf '%s\n' 'gui-wm/mangowm ~amd64' 'gui-libs/scenefx ~amd64' > /etc/portage/package.accept_keywords/mangowm
# GURU's checksum for 0.19.1 no longer matches GitHub's tarball (tag moved
# upstream); 0.19.0 still verifies. Remove this once GURU fixes it.
mkdir -p /etc/portage/package.mask
echo '>=gui-wm/mangowm-0.19.1' > /etc/portage/package.mask/mangowm

step "6.4 qtile, mangowm, foot, rofi"
emerge --noreplace x11-wm/qtile gui-wm/mangowm gui-apps/foot x11-misc/rofi
which qtile mango foot rofi

step "done"
echo "CHAPTER 6 INSTALLED. Reboot (for the NVIDIA module), then try guide 6.5-6.7 as yourself."
