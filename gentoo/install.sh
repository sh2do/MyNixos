#!/usr/bin/env bash
# Put the Gentoo desktop in place from this repo.
#
#   gentoo/install.sh          link ~/.config entries to gentoo/home/.config (as you)
#   sudo gentoo/install.sh --system
#                              copy gentoo/system/* into / (scripts, greetd, Portage config)
#
# Home configs are symlinks, so editing ~/.config/qtile/config.py edits the repo.
# Anything already there that isn't our link is moved to <name>.bak-<date> first.
# Safe to re-run.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
stamp=$(date +%F-%H%M%S)

link_home() {
    [ "$(id -u)" -ne 0 ] || { echo "run without sudo for the home links" >&2; exit 1; }
    mkdir -p ~/.config
    for src in "$here"/home/.config/*; do
        name=$(basename "$src")
        dst=~/.config/$name
        if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
            continue
        fi
        if [ -e "$dst" ] || [ -L "$dst" ]; then
            mv "$dst" "$dst.bak-$stamp"
            echo "backed up $dst -> $dst.bak-$stamp"
        fi
        ln -s "$src" "$dst"
        echo "linked $dst"
    done

    # Scripts (forge-wall, ...) go one by one into ~/.local/bin, next to claude.
    mkdir -p ~/.local/bin
    for src in "$here"/home/.local/bin/*; do
        dst=~/.local/bin/$(basename "$src")
        [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ] && continue
        [ -e "$dst" ] && mv "$dst" "$dst.bak-$stamp" && echo "backed up $dst"
        ln -sf "$src" "$dst"
        echo "linked $dst"
    done

    # Wallpapers and a first palette, so every config's colour include exists
    # before the first session starts.
    ~/.local/bin/forge-wall fetch || echo "wallpaper fetch failed; run forge-wall fetch later" >&2
    ~/.local/bin/forge-wall init

    # tmux plugins: plain clones, loaded by run-shell in tmux.conf.
    plugins=~/.local/share/tmux/plugins
    mkdir -p "$plugins"
    for repo in tmux-plugins/tmux-sensible christoomey/vim-tmux-navigator \
                tmux-plugins/tmux-yank tmux-plugins/tmux-resurrect tmux-plugins/tmux-continuum; do
        [ -d "$plugins/${repo#*/}" ] || git clone -q --depth 1 "https://github.com/$repo" "$plugins/${repo#*/}"
    done
}

install_system() {
    [ "$(id -u)" -eq 0 ] || { echo "--system needs sudo" >&2; exit 1; }
    cd "$here/system"
    find . -type f ! -name world | while read -r f; do
        dst="/${f#./}"
        if [ -f "$dst" ] && cmp -s "$f" "$dst"; then
            continue
        fi
        [ -f "$dst" ] && cp -a "$dst" "$dst.bak-$stamp" && echo "backed up $dst"
        install -D -m "$(stat -c %a "$f")" "$f" "$dst"
        echo "installed $dst"
    done
    # The login screen runs as the greetd user, which can't read your home:
    # give it the bitmap font and its wallpaper (from build-tools.sh and forge-wall fetch).
    user=${SUDO_USER:-${FORGE_USER:-}}
    home=$( [ -n "$user" ] && getent passwd "$user" | cut -d: -f6 )
    if [ -n "$home" ]; then
        # qtile's emerge widget reads /var/log/emerge.log (root:portage 0660).
        id -nG "$user" | grep -qw portage || { gpasswd -a "$user" portage >/dev/null && echo "added $user to portage"; }
        wall=$home/.local/share/wallpapers/forge/rotation/wallhaven-1pd22w.png
        if [ -f "$wall" ]; then
            install -D -m 644 "$wall" /usr/share/backgrounds/forge/greeter.png
            echo "installed /usr/share/backgrounds/forge/greeter.png"
        fi
        if [ -d "$home/.local/share/fonts/mxplus" ]; then
            install -d /usr/local/share/fonts/mxplus
            install -m 644 "$home"/.local/share/fonts/mxplus/*.ttf /usr/local/share/fonts/mxplus/
            fc-cache -f /usr/local/share/fonts/mxplus >/dev/null
            echo "installed the MxPlus font for the login screen"
        fi
    else
        echo "run with sudo (or FORGE_USER=name) to copy the login screen's font and wallpaper" >&2
    fi

    echo
    echo "World file not touched. To install the same packages:"
    echo "  emerge --ask --noreplace \$(cat $here/system/world)"
}

case "${1:-}" in
    --system) install_system ;;
    "") link_home ;;
    *) echo "usage: $0 [--system]" >&2; exit 2 ;;
esac
