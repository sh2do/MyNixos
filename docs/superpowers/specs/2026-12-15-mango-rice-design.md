# Mango rice: replace Umbriel with mangowc

## Intent

The second login session next to niri moves from Umbriel to mangowc (mango). The user didn't like how Umbriel *handles*, so the compositor goes. They also want a fresh start, so the Umbriel look goes with it: the slate palette, the raven, the viper, the island, the chain, the seasons on that desktop, the ink and grain shaders, its wallpapers and its terminal theme. Mango gets a new rice of its own, built around tiling styles that alternate.

niri and its pond-glass rice stay as they are, apart from the moves the wipe forces on them (see Constraints).

## Goals

- A `mango` session in SDDM in place of Umbriel. Umbriel is completely gone: its flake inputs, its NixOS and Home Manager modules, `modules/umbriel`, its tests and docs.
- **Tiling:** only three layouts, tile, dwindle and grid.
  - Each tag has its own starting layout, alternating 1 tile, 2 dwindle, 3 grid, 4 tile, and so on up to 9.
  - Mod+Tab cycles the current tag through tile → dwindle → grid. No other layout ever comes up in the cycle.
  - Super + ` (grave, the ~ key) opens mango's overview.
- **Palette "Plum, overgrown"** across the compositor, the shell, the launcher and the terminal stack:
  - `#171216` bg, `#1f181d` surface, `#3a2d36` line/unfocused border
  - `#e8a0b4` dusty rose (secondary: tags that have windows, highlights)
  - `#a8c47a` lichen green (focus: focused border, the current tag, prompts)
  - `#f2e4e1` cream text, `#a8939f` muted text, `#6b5563` faint/empty
- **Bar: floating islands.** Three separate rounded pods over the top gap, with wallpaper showing between them:
  - left pod: the tag dots (lichen pill = current, rose = has windows, grey = empty) and the layout glyph (▥ tile, ◩ dwindle, ▦ grid);
  - centre pod: the clock and the song playing; it grows down to show notifications and the volume/brightness OSD;
  - right pod: weather, phone, power/fan, game, focus, battery and a power menu.
- **Windows: frosted.**
  - Medium gaps (about 10 px) and 12 px corners.
  - Mango's blur behind windows and layers.
  - Unfocused windows slightly translucent; the focused window more solid, with the lichen border.
  - A soft shadow.
  - Gentle open, close and move animations, using mango's own (mango has no custom shaders).
- **Launcher: Vicinae** (nixpkgs `vicinae` 0.29.2), themed Plum, on Mod+Space. Its clipboard and emoji take over what rofi and cliphist do in that session.
- **Features shared with niri:** weather, phone link, focus mode, game calm, power profile and fan, sounds, the lock screen and DPMS. They are copied into the new shell at build time, as Umbriel's build did.
- **A new wallpaper set** in plum and moss tones, with a small wallpaper picker in the shell.
- **The terminal stack in Plum.** kitty, Starship, kew and cava are pointed at `~/.config/mango-term`, and only for launches made inside mango.

## Non-goals

- No raven, viper, spider, chain or other creature on the mango desktop. No live weather scenes like Umbriel's rain or storm.
- No change to how niri looks or behaves.
- No scroller, monocle or deck layouts on mango.
- No day/night palette swap. Plum is used at all hours.

## Anti-goals (it fails if…)

- …niri's live session breaks, or its raven mascot (`RICE_MASCOT=raven`) or the seasons stop working.
- …the blur and translucency make mango noticeably heavy on the laptop at idle. The shell follows the rice CPU rules: capped Timers at 5–10 Hz while idle and no always-on FrameAnimation.
- …anything mango-specific leaks into a niri login. As with Umbriel, no session environment goes into the systemd user manager.

## Constraints

- **The things Umbriel shares with niri must move, not be deleted:**
  - `modules/shell/default.nix` copies `RavenBody.qml`, `RavenLife.qml`, `raven-mood.js`, `season.js`, `Season.qml`, `SeasonField.qml` and `SeasonTrinkets.qml` from `modules/umbriel/shell`. These move into `modules/shell`.
  - `modules/boot` renders `modules/umbriel/raven-art/art.svg` for Plymouth. `raven-art/` moves to `modules/shell/raven-art` or `modules/boot`.
  - The tests that cover the moved files stay: night, raven-mood, season, raven-interface.
- **Shared scripts that branch on `UMBRIEL_SOCKET` gain a mango branch:**
  - `modules/lock/rice-dpms.sh` (and its test) turns the monitors off and on;
  - the quit/logout in `modules/rofi/rice-menu.sh` (and its test).
  - Mango sets `MANGO_INSTANCE_SIGNATURE`/socket env for `mmsg`. The builder checks the exact variable.
- **Comments and docs that name Umbriel are updated:** the SDDM session picker comment, the Plymouth script comment, `modules/theme`, `modules/terminal`, `modules/weather`, the shared QML/JS headers, README, `docs/RICE.md`. `docs/UMBRIEL-CHECKLIST.md` becomes a `docs/MANGO-CHECKLIST.md`. Old specs and plans in `docs/superpowers` are history and stay as they are.
- **How the user works:** they switch with `nh os switch`; never run sudo; never kill the live `qs -c rice`; test the shell from scratch copies for a few seconds under `dbus-run-session`.
- Leave the uncommitted Tailscale and Flatpak changes in `configuration.nix` and `modules/gaming` alone.

## Approaches considered

1. **(Picked) A new standalone Quickshell config `qs -c mango` in `modules/mango`.** It talks to mango through `mmsg watch all-tags` / `watch all-clients` / `watch focusing-client`, and the shared features are copied in from `modules/shell`. Mango changes can't break niri.
2. Make niri's shell run on both compositors. Rejected: every mango change would risk the main session, and the pond-glass structure would leak into Plum.
3. Waybar, a launcher and swaync. Rejected: a centre pod that grows to show notifications isn't possible, and it would lack the polish of the niri rice.

Launchers looked at: a custom Quickshell one, Vicinae, Walker, Anyrun, Sherlock, Fuzzel, Tofi. The user picked **Vicinae**.

## Shape

- **NixOS side** (`configuration.nix`): drop the `umbriel` import and `programs.umbriel`, and add `programs.mango.enable = true` (nixpkgs module). Mango ships `mango-portals.conf`; check that screenshare and screenshots work through the portal it names.
- **`flake.nix`:** remove the `umbriel` and `xdg-desktop-portal-umbriel` inputs and update the description; `flake.lock` follows.
- **`modules/mango/`** (Home Manager, takes `./umbriel`'s place in `modules/home.nix`):
  - `default.nix` writes `~/.config/mango/config.conf`, the `mango-term` files, the wallpapers, the Vicinae theme and settings, and the shell, and restarts the shell on switch inside a live mango session (as `restartUmbrielShell` did).
  - `config.conf` covers:
    - the Plum border colours, gaps, radius, blur, shadow, opacity and animations;
    - the `tag_rule`s for the alternating layouts, and the layout cycle limited to tile/dwindle/grid;
    - binds ported from `modules/umbriel/binds.nix` / niri's `binds.kdl` so muscle memory carries over, plus Mod+Tab and Super+`;
    - autostart: `qs -c mango`, the `wl-paste --watch cliphist store` watcher only if Vicinae's clipboard doesn't replace it, kdeconnectd, the Vicinae server, and swayidle/lock as niri does it.
  - `shell/`: `shell.qml`, the bar pods, the notification server in the centre pod, the OSD, the wallpaper picker, `Mango.qml` (the `mmsg` IPC singleton) with a pure JS helper and a test, and a `Palette.qml`.
- **Tests** follow the existing `tests/` style. The Umbriel-only tests are removed.

## Left to the builder

- The exact `config.conf` keys. Mango 0.18.2's man page doesn't cover config, so use the upstream wiki/default config, and confirm whether `circle_layout` (or a similar option) limits `switch_layout`. If nothing limits it, Mod+Tab runs a tiny script that reads the tag's current layout through `mmsg` and dispatches `setlayout` to the next of the three.
- The exact values for blur, opacity, shadow and animation curves, inside the "frosted, gentle" brief.
- Choosing the wallpapers (wallhaven, pinned hashes like Umbriel's set). Plum, rose and moss moods, about 8.
- Vicinae theming details (its theme TOML), and whether it runs as a user service or from autostart.
- The fullscreen behaviour of the pods: they hide for a fullscreen focused window, except for critical notifications.
