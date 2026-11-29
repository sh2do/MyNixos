# Gentoo rice — design

Date: 2026-11-29
Status: identity picked (Forge, minimal); phase 1 in progress

## Intent

Project 2 of the Gentoo experiment (project 1 was the install,
`2026-11-28-gentoo-dualboot-install-design.md`). Gentoo gets its **own look**,
not a copy of the NixOS koi rice or Umbriel's slate. The point is to learn
ricing, so the work is split into small pieces that each leave a usable
desktop behind.

Decided:

- **New identity**, its own palette and motifs.
- **Configs live in this repo** under `gentoo/`. `gentoo/install.sh` links
  `~/.config` entries to `gentoo/home/.config` and copies `gentoo/system`
  into `/` (with `--system`). The repo is cloned on Gentoo at `~/MyNixos`.
- **Two bars, one shell.** qtile keeps its own Python bar; mango gets a bar
  from our Quickshell shell, and both get its desktop widgets and music card.
  They share the palette engine, the menus and the lock.

## Where it starts (done)

- Both compositors boot from greetd + tuigreet (tty7), with the niri keybinds
  ported (`gentoo/home/.config/qtile/config.py`, `.../mango/config.conf`).
- fish (login shell), starship, zoxide, direnv, fzf, tmux and its plugins,
  eza, bat, lazygit, yazi, gh, neovim with the LazyVim dotfiles. The same
  abbreviations as NixOS, with Portage stand-ins for `nh` (`update`,
  `rebuild`, `clean`, `ei`, `es`, `eu`).
- kitty, foot, rofi, waybar (mango, temporary), mako, swaylock, swayidle.
- Placeholder colours: Catppuccin Mocha, plus the NixOS starship prompt.

## Identity

**Forge, kept minimal.** Picked 2026-11-29 over Savanna dusk and Phosphor.

- **Palette:** charcoal and soot surfaces, ember orange (`#e8742a`) as the hot
  accent, brass (`#c9a227`) for secondary highlights, steel (`#7a8fa6`) as the
  cool counterpoint, warm ash-white text.
- **Minimal, not over the top.** No furnace animations, sparks or sounds. The
  identity is the palette, the type and the wallpapers. Widgets earn their
  place by doing something useful.
- **Wallpapers:** curated, calm and graphic: lots of dark negative space with
  one warm accent, rather than busy fire photos.
- **Our own design, muted.** (2026-11-29: an earlier pass borrowed another
  rice's bar, widgets and font; all of that was removed.) Greys do most of the
  work; ember appears only where something is active, playing or hot. Brass
  and steel are rare secondary marks.

### qtile's own profile: violet and pink (2026-11-29)

qtile gets its own identity next to Forge, lighter and less muted: "like some
of the wallpapers but lighter, a lot of violets and pinks, no baby blues".
`wayland-session` exports `FORGE_PROFILE=qtile` for qtile (`forge` for mango)
and `forge-wall` switches everything per profile:

| | forge (mango) | qtile |
|---|---|---|
| seed | `#e8742a` ember | `#b78ce0` soft violet |
| matugen config | `matugen/config.toml` | `matugen/config-qtile.toml` (same templates) |
| image scheme | `scheme-content`, prefer saturation | `scheme-vibrant`, prefer closest to the seed, `--lightness-dark 0.06` |
| hue band (else seed) | 345°–55° | 255°–350° (violet to pink, no blues or cyans) |
| wallpapers | `wallpapers/forge/{rotation,saved}` | `wallpapers/qtile/{rotation,saved}` |
| current wallpaper | `~/.cache/forge/current` | `~/.cache/forge/current-qtile` |

The custom colours keep the Forge key names so every template (and the
Quickshell `colors.json`) works unchanged, but in the qtile profile they mean:
**ember** `#f2a0c4` light pink ("live"), **brass** `#c3a3f0` lilac, **steel**
`#a593ad` mauve-grey (never blue). Surfaces stay dark for readability but are
tinted plum (`#231b2c` surface from the seed); accents are pastel
(primary `#dfb9ff`). Terminal blue leans periwinkle (`#9d9cf0`).
Output paths are shared: only one session runs at a time, and session start
runs `forge-wall restore`, which regenerates for that profile.

Wallpapers (`qtile-rotation` / `qtile-saved` in `gentoo/wallpapers.txt`):
landscapes, skies, flowers and one abstract, in lilac and rose rather than
neon. All eight rotation pictures pass the hue band with the seed bias.

## Design language

- **Type:** JetBrains Mono everywhere (bar, widgets, terminals, greeter), with
  Symbols Nerd Font for icons. Numbers tabular. Sizes: 11 px labels, 13 px
  body, 22–40 px for the one big number on a card (time, temperature).
- **Surfaces:** cards and the bar use `surface_container` at ~92% opacity,
  1 px `outline_variant` border, 12 px radius on cards, 10 px on windows.
  No blur, no glow, no gradients. A card's title is a small lowercase label in
  `on_surface_variant`, top-left; there are no title bars or handles.
- **Colour use:** text `on_surface`, secondary text `on_surface_variant`,
  separators and empty states `outline_variant`. Ember (`ember_source`) marks
  "live": the focused workspace, the playing track's progress, a hot sensor.
  Nothing else is coloured.
- **Motion:** 150–200 ms ease-out on show/hide and value changes only. Nothing
  animates while idle.
- **Behaviour:** every widget is useful at a glance and clickable for the
  obvious action (play/pause, open the mixer, open the calendar app).
  Everything reads `~/.cache/forge/colors.json` live, so a wallpaper change
  recolours it without a restart.

## Shape

```
          wallpaper change / timer / picker
                         │
                         ▼
                   forge-wall (port of rice-wall)
                         │  matugen, seeded or tinted toward the identity
                         ▼
   ┌─────────┬────────┬──┴─────┬─────────┬──────────┬────────────┐
   ▼         ▼        ▼        ▼         ▼          ▼            ▼
qtile      mango    kitty/   rofi     starship   colors.json   tuigreet
colors.py  colors   foot     .rasi    .toml      (Quickshell,  (greetd
           .conf    colors                       lock)         --theme)
```

- **One writer.** As on NixOS, only the wallpaper script writes theme state.
  Everything else reads the files matugen writes.
- **Identity bias.** matugen is fed the wallpaper but its output is pulled
  toward the identity's accent (or the wallpapers are curated to match), so a
  stray blue wallpaper can't turn the forge blue.

## Phases

Each phase ends with a desktop you'd keep using.

### Phase 1 — Palette engine

- Install `x11-misc/matugen` (GURU, `~amd64`) and `gui-apps/awww` (GURU,
  no keywords: accept the one version).
- Port `modules/theme/rice-wall.sh` to `gentoo/` (no Nix store paths; plain
  `~/.local/bin`). Templates for qtile (`colors.py`), mango (an
  `include`-able `colors.conf`), kitty, foot, rofi, starship, GTK and
  `colors.json`.
- A small curated wallpaper set for the chosen identity, fetched by ID and
  checked by hash like the NixOS rotation.
- Done when: `forge-wall next` recolours kitty, rofi, starship and both
  compositors' borders without a restart (qtile `reload_config`,
  mango `mmsg` reload).

### Phase 2 — qtile: the workshop

qtile's bar is Python, so this is where the custom widgets go.

- Bar (calm, one line, 28 px), in the qtile profile's colours:
  - left: groups · **library** button (bookshelf glyph + "library") · the
    focused window's title;
  - centre: the **latest notification** (qtile's `widget.Notify` is the
    notification server, drawn by `widgets/notify.py`: bell, summary, dimmed
    shortened body; critical in the urgent colour and kept until clicked).
    Click dismisses, scroll walks the history, right click runs the default
    action. mako does not run under qtile;
  - right: packages · emerge (only while building) · now playing · cpu ·
    gpu · volume · battery · clock.
- **Library** (`forge-library`, Super+P in qtile and mango, also the bar
  button): a rofi menu of categories → commands. Packages (sync, update
  world, install…, search…, remove…, depclean, news, installed, dispatch-conf,
  preserved-rebuild, build log; revdep-rebuild/eix if installed), System
  (services, kernel log / syslog if present, disk usage incl. btrfs, sensors
  if installed, btop, nmtui, bluetoothctl, pulsemixer), Rice (next/pick
  wallpaper, reload the compositor, edit configs). Each command runs in
  `kitty --class forge-library` (floating) through a wrapper that shows the
  command, runs it and waits for Enter. `forge-library packages` jumps to a
  category. Only tools that exist are listed.
- Widgets written in Python, in `gentoo/home/.config/qtile/widgets/`:
  - **emerge**: shows "14/78 kitty" while Portage builds, from
    `/var/log/emerge.log` (readable by the `portage` group), idle otherwise.
  - **heat**: CPU load and temperature, plain text that turns ember when hot.
  - **gpu**: whether the NVIDIA card is awake (runtime PM state), plus
    `nvidia-smi` load when it is.
  - **packages**: `pkgs 839 · 5↑ · 2d`: installed (from `/var/db/pkg`),
    updates waiting for @world (`emerge -puDN @world` as the user in a
    background thread, ~7 s: hourly, on click, and after a sync or merge at
    most every 5 min; hidden when 0), and the tree's sync age (lilac after a
    week). Click opens the library at Packages.
  - volume, battery, network, clock, matching the palette.
- ScratchPads: a drop-down kitty, btop and pulsemixer.
- Done when: the bar shows a live emerge build, and nothing in it polls
  faster than it needs to.

### Phase 3 — the Forge shell (Quickshell)

One Quickshell config, `~/.config/quickshell/forge`, started in both sessions
(`qs -c forge`). Written from scratch for this rice.

- **Bar (mango only; qtile keeps its Python bar).** 32 px, top, full width,
  inset 6 px from the edges, 10 px radius.
  - left: tags as small pills (number; focused = ember fill, occupied =
    `on_surface`, empty = `outline_variant`), then the focused window's title.
  - centre: now playing (`title · artist`, a 2 px progress line under it in
    ember); hidden when nothing plays. Click = play/pause, scroll = next/prev.
  - right: system tray, network, volume, battery, clock (`ddd dd mmm  HH:MM`).
  - Data: mango through `mmsg watch` (tags, focused title), MPRIS, PipeWire,
    UPower, NetworkManager, SystemTray — Quickshell's own services where they
    exist.
- **Desktop widgets (both sessions),** a column of cards on the bottom layer
  (under windows) at the right edge, namespace `forge-desktop`:
  1. **Music:** album art (96 px, rounded 8), title, artist · album, a seek
     bar you can click, elapsed / length, prev · play/pause · next, and the
     player's name. Follows the active MPRIS player (kew, Spotify, Firefox).
     Shown only while a player exists.
  2. **Clock & calendar:** large time, date, the month grid with today marked.
  3. **System:** CPU, memory and disk as thin bars with numbers; CPU package
     temperature; NVIDIA awake/asleep (never wakes it).
  4. **Weather:** Open-Meteo (no key), Nairobi by default: now, feels-like,
     and the next 3 periods. Refreshes every 20 min; keeps the last reading
     offline.
  5. **Emerge:** shown only while Portage builds: `n of m`, the package, and a
     thin progress bar (same log parsing as qtile's widget).
- **Notifications:** mako under mango (restyled to the design language);
  under qtile the bar itself is the notification server.
- **Music player:** kew (terminal, as on NixOS) and Spotify; both speak MPRIS,
  so the bar, the card and the media keys follow either.
- Done when: both sessions show the cards, mango shows the bar, the music card
  controls kew and Spotify, a wallpaper change recolours everything live, and
  the shell idles under ~1% CPU.

### Phase 4 — Shared pieces

- Port `rice-menu` (wifi, bluetooth, audio, power, clipboard with cliphist)
  to the new rofi theme.
- Lock: a Quickshell lock in the identity's style; swaylock stays as the
  fallback.
- Login (done early, 2026-11-29): greetd runs `forge-greeter`, which starts
  gtkgreet on a locked-down mango session (no binds that start programs),
  a muted card in the design language over a calm wallpaper. tuigreet is
  the fallback if mango can't start. The greeter can't read `~/.cache/forge`, so its
  colours are static.
- The fastfetch logo.
- Done when: one wallpaper change recolours every piece.

### Phase 5 — Later

- More cards if they earn their place (a todo list, a timer).
- Recovery and snapshots stay in project 3.

## Constraints

- `~amd64` only where needed, each in its own `package.accept_keywords` file
  with a comment.
- No polling loops faster than 1 s in the bars; anything animated stops when
  hidden.
- Every config change goes through the repo; `~/.config` holds only links.
- NixOS stays untouched by this project apart from new files under
  `gentoo/` and `docs/`.

## Open questions

- (Resolved 2026-11-29) Should qtile and mango share the wallpaper? No: each
  desktop has its own rotation, current wallpaper and palette profile.
