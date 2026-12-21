# MyNixos

NixOS flake config: niri with a hand-built rice (Quickshell bar, rofi menus, matugen colours from rotating wallpapers, video lock and login screens), a second session on the mango (mangowc) compositor, NVIDIA, Home Manager.

## Layout

```
flake.nix / flake.lock        flake entry point (host: nixos)
configuration.nix             system config; imports modules/
hardware-configuration.nix    generated hardware config
hp-wmi-omen.nix               HP Omen hp-wmi kernel module
modules/
  desktop.nix                 packages and services for the rice
  home.nix                    Home Manager entry; imports the per-user modules
  niri/                       niri config split by block (KDL), deployed by HM
  theme/                      rice-wall + matugen templates (niri, rofi, foot, starship, drips)
  terminal/                   foot, fastfetch, first-terminal fetch for fish
  rofi/                       launcher theme and rice-menu (apps, clipboard, power, wifi, ...)
  shell/                      Quickshell bar: top pill, auto-hide bottom bar with koi or a raven, OSD, notifications
  lock/                       Quickshell video lock screen, rice-lock, swayidle
  sddm/                       SDDM video login theme
  look/                       polkit agent, cursor, icon and GTK themes (every session)
  backup/                     rice-backup (restic) and its daily timer
  mango/                      the mango session: config.conf, mango-wall, the pods shell (shell/), Vicinae, terminal
tests/                        bash and node tests for the rice scripts and the mango config (bash tests/<name>-test.sh, nix run nixpkgs#nodejs -- tests/<name>-test.js)
docs/                         RICE.md (the guide), MANGO-CHEATSHEET.md, MANGO-CHECKLIST.md, superpowers/ (specs and plans)
dotfiles/                     older ghostty, niri, nvim configs (reference only)
```

For the full guide (theming flow, every key, menus, lock and recovery, adding wallpapers, tests and roadmap), see **[docs/RICE.md](docs/RICE.md)**.

## How the theming works

`rice-wall` owns the wallpaper. It picks from `~/.local/share/wallpapers/rotation`, shows it with awww, and runs matugen, which rewrites the colour files in `~/.config` and `~/.cache/rice`. Everything else (niri borders, the bar, rofi, foot, starship) reads those files. A systemd user timer runs `rice-wall next` every 45 minutes.

## Keys

| Key | Action |
| --- | --- |
| `Mod+Space` | launcher |
| `Mod+Alt+V` | clipboard history |
| `Mod+Shift+Q` | power menu |
| `Mod+Alt+W` / `Mod+Ctrl+W` | next wallpaper / wallpaper picker |
| `Mod+T` | foot (floating) |
| `Super+Alt+L` | lock (also after 5 min idle; screens off at 10 min) |

## mango desktop

A second session next to niri, on the [mango](https://github.com/DreamMaoMao/mangowc) (mangowc) compositor. niri is untouched; pick either one at login (the session name sits under the password field; press Left or Right, or click it).

- **Config:** `modules/mango/config.conf`, checked by `tests/mango-config-test.sh`. Keys follow niri wherever mango has an equivalent; `Mod+Shift+E` opens the power menu and `Super+Alt+L` locks (the shared `rice-lock`).
- **Cheat sheet:** [docs/MANGO-CHEATSHEET.md](docs/MANGO-CHEATSHEET.md) lists every bind and what the desktop can do; `Super+Shift+/` opens it in a floating terminal. After a switch, walk through [docs/MANGO-CHECKLIST.md](docs/MANGO-CHECKLIST.md).
- **Look:** "Plum, overgrown": frosted windows, tile / dwindle / grid layouts that alternate per tag (`Super+Tab` cycles, `` Super+` `` is the overview), three pods (tags, centre clock with notifications and OSD, status), Vicinae on `Super+Space` and a wallpaper picker on `Super+Ctrl+W`.
- **Wallpapers:** `mango-wall` remembers which of `~/.local/share/wallpapers/mango` the shell shows (state in `~/.local/state/mango`). There is no rotation. `mango-wall list` prints the ids, `mango-wall current` the one in use and `mango-wall set ID` switches.
- **The raven's art:** `modules/shell/RavenBody.qml` is generated; don't edit its paths by hand. Change the parts in `modules/shell/raven-art/art.js` (or the template `RavenBody.qml.in`), then run `nix run nixpkgs#nodejs -- modules/shell/raven-art/art.js && nix run nixpkgs#nodejs -- modules/shell/raven-art/gen-qml.js`. `art.svg` is a preview of the parts.
- **Niri only (no raven, seasons or night shift on mango):** `RICE_NIGHT=1` forces night and `RICE_NIGHT=0` day on the niri bar; `RICE_RAVEN_DEBUG=1` makes its raven ruffle and preen every 20 s.

## Phone link

KDE Connect links an Android phone over the LAN (no cloud): phone notifications show on the desktop, a phone chip on the bar (battery and a connected dot; click rings the phone, right-click sends a file; hidden until a phone is paired), and `phone-alert "<message>"` pings the phone, e.g. `nh os switch; phone-alert "switch done"`. Critical desktop notifications are forwarded to the phone too (`RICE_PHONE_FORWARD=off` turns that off). More in [docs/RICE.md](docs/RICE.md#phone-link).

**Pair it once:**

1. Install **KDE Connect** on the phone (F-Droid or Play Store) and open it.
2. Put the phone on the same Wi-Fi as this machine.
3. On the phone, tap this machine in KDE Connect and request pairing, then accept on the desktop. Or from the desktop: `kdeconnect-cli --refresh; kdeconnect-cli --list-devices` for the phone's id, then `kdeconnect-cli --pair -d <id>` and accept on the phone.
4. Test with `phone-alert "hello"`.
5. Phone buttons: the KDE Connect app's "Run command" lists lock, play/pause, next/previous, volume, mute, next wallpaper, screenshot to phone, sleep and shut down. Every switch sets them; after pairing a new phone, run `phone-commands`. Edit the list in `modules/shell/phone-commands.sh`, not in the app.

## Backups

`rice-backup` backs up `$HOME` with restic (encrypted, deduplicated) once a day from a user timer, at idle priority and only on mains power. It skips caches, Steam, the Trash, `node_modules`, `.direnv`, nix `result` links, VM images and ISOs in Downloads, and keeps 7 daily, 4 weekly and 6 monthly snapshots. Nothing is backed up until you choose where to:

1. Plug in a USB drive (it mounts at `/run/media/Zaion/<label>`) and run `rice-backup init /run/media/Zaion/<label>/restic`. Or, for off-site, a Backblaze B2 bucket: put `B2_ACCOUNT_ID=...` and `B2_ACCOUNT_KEY=...` in `~/.config/rice-backup/env` (mode 600), then `rice-backup init b2:<bucket>:laptop`. Any restic repository works (`sftp:`, `rclone:`, ...).
2. Copy `~/.config/rice-backup/password` into a password manager. Without it the backups can't be read.
3. `rice-backup now` for the first one; `rice-backup status` shows the last snapshot; `rice-backup restore <path> [snapshot]` restores into `~/restore/<date>/`, never over the original.

With the drive unplugged the daily run just skips. After 7 days without a backup you get one warning a day on the phone and the desktop; a failed backup goes to the phone. More in [docs/RICE.md](docs/RICE.md#backups).

## Rebuild

```sh
nh os switch
# or: sudo nixos-rebuild switch --flake /etc/nixos#nixos
```

## Recovery

- Lock screen stuck: switch to a TTY (`Ctrl+Alt+F3`), log in and run `loginctl unlock-sessions` as root.
- Login screen broken: from a TTY, `sudo nixos-rebuild switch --rollback`.

## Fresh install

```sh
git clone git@github.com:sh2do/MyNixos.git /etc/nixos
sudo nixos-generate-config --show-hardware-config > /etc/nixos/hardware-configuration.nix
sudo nixos-rebuild switch --flake /etc/nixos#nixos
```
