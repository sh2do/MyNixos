# Gentoo rice — design

Date: 2026-11-29
Status: draft, identity to pick (see Identity)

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
- **Two bars, two personalities.** qtile keeps its own Python bar; mango gets
  a Quickshell shell. They share the palette engine, the menus and the lock.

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

Three directions. Pick one before phase 1; the phases don't change, only
the palette, fonts and motifs.

1. **Forge (recommended).** Gentoo compiles everything, so the desktop is a
   workshop. Charcoal and soot with ember orange, brass and a cool steel
   accent. Motifs: embers that glow with CPU load, a furnace that lights while
   `emerge` runs, sparks on notifications, a quench-hiss for errors.
   It's the only one that ties the look to something Gentoo actually does.
2. **Savanna dusk.** Nairobi's golden hour: amber sky, acacia silhouettes,
   red earth. The sky follows the real sun (sunrise/sunset from the existing
   Open-Meteo weather code), dusk deepens through the evening.
3. **Phosphor.** A CRT terminal: amber or green on black, monospace
   everywhere, scanlines on the lock, ASCII art fastfetch. Cheapest to build,
   least to animate.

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

- Bar layout and spacing in the identity's style; groups with names or
  glyphs instead of 1–9.
- Widgets written in Python, in `gentoo/home/.config/qtile/widgets/`:
  - **emerge**: shows "14/78 kitty" while Portage builds, from
    `/var/log/emerge.log` (readable by the `portage` group), idle otherwise.
  - **heat**: CPU load and temperature as the identity's motif (embers).
  - **gpu**: whether the NVIDIA card is awake (runtime PM state), plus
    `nvidia-smi` load when it is.
  - volume, battery, network, clock, matching the palette.
- ScratchPads: a drop-down kitty, btop and pulsemixer.
- Done when: the bar shows a live emerge build, and nothing in it polls
  faster than it needs to.

### Phase 3 — mango: the showroom

The eye-candy side: scenefx blur, shadows, rounded corners, Quickshell.

- `Compositor.qml` talking to mango through `mmsg` (tags, focused window,
  layout). It is the only file that knows about mango, like `Niri.qml` on
  NixOS.
- A new Quickshell bar in the identity's style (not the koi bar), an OSD for
  volume and brightness, and notification cards (replacing mako on mango).
- Retire waybar.
- Done when: mango runs with Quickshell only and idles under ~2% CPU.

### Phase 4 — Shared pieces

- Port `rice-menu` (wifi, bluetooth, audio, power, clipboard with cliphist)
  to the new rofi theme.
- Lock: a Quickshell lock in the identity's style; swaylock stays as the
  fallback.
- tuigreet colours from the palette (`--theme`), and the fastfetch logo.
- Done when: one wallpaper change recolours every piece.

### Phase 5 — Later

- Port the weather and season layer if the identity uses it (Savanna would).
- Sounds made with sox at build time, as on NixOS.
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

- Which identity?
- Should qtile and mango share the wallpaper, or each have its own rotation?
- Keep tuigreet, or build a themed greeter (a Quickshell greeter under
  greetd) once the lock exists?
