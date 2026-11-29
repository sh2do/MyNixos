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
- **Two bars, two personalities.** qtile keeps its own Python bar; mango gets
  rs-yambar and rs-wwidget desktop widgets (flat, minimal). They share the
  palette engine, the menus and the lock.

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
- **Reference for mango:** [fxmfxmfx/mango-dotfiles](https://github.com/fxmfxmfx/mango-dotfiles)
  (MIT, also mango on Gentoo): flat panels, square corners, a bitmap VGA font,
  a thin text bar and draggable desktop widgets.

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
  - **heat**: CPU load and temperature, plain text that turns ember when hot.
  - **gpu**: whether the NVIDIA card is awake (runtime PM state), plus
    `nvidia-smi` load when it is.
  - volume, battery, network, clock, matching the palette.
- ScratchPads: a drop-down kitty, btop and pulsemixer.
- Done when: the bar shows a live emerge build, and nothing in it polls
  faster than it needs to.

### Phase 3 — mango: the flat desk

Minimal and flat, after fxmfxmfx/mango-dotfiles, but in Forge colours and
from our own palette engine. Their tools are MIT and built for mango:

- **Bar:** [rs-yambar](https://github.com/fxmfxmfx/rs-yambar), a small Rust
  layer-shell bar with `mango-workspaces`, clock, cpu, memory, network and
  pulse modules. It has no battery module, so battery is a `script` module.
  Its config is a matugen template (`~/.cache/forge/rs-yambar.toml`).
- **Widgets:** [rs-wwidget](https://github.com/fxmfxmfx/rs-wwidget): clock,
  calendar and system cards you drag by their title bar (16 px grid). They
  repaint only when something changes and poll every 5 s. Its `[colors]`
  come from a matugen template.
- **Look:** square corners, 1–2 px borders, small gaps, no blur or heavy
  shadows; the MxPlus IBM VGA 8x16 font on the bar, widgets and terminal.
- Both built from source with cargo (Rust 1.99 is installed) into
  `~/.local/bin`, pinned to a commit.
- Retire waybar. mako stays, restyled flat.
- Done when: mango runs with rs-yambar and rs-wwidget, both recolour on a
  wallpaper change, and the desktop idles under ~1% CPU.

### Phase 4 — Shared pieces

- Port `rice-menu` (wifi, bluetooth, audio, power, clipboard with cliphist)
  to the new rofi theme.
- Lock: a Quickshell lock in the identity's style; swaylock stays as the
  fallback.
- Login (done early, 2026-11-29): greetd runs `forge-greeter`, which starts
  gtkgreet on a locked-down mango session (no binds that start programs),
  flat Forge card over the prism wallpaper. tuigreet is the fallback if
  mango can't start. The greeter can't read `~/.cache/forge`, so its
  colours are static.
- The fastfetch logo.
- Done when: one wallpaper change recolours every piece.

### Phase 5 — Later

- More rs-wwidget panels if they're useful (weather from Open-Meteo, an
  emerge-progress card).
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

- Should qtile and mango share the wallpaper, or each have its own rotation?
