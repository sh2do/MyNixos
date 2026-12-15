# Mango Rice Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Umbriel session with a mangowc session that has its own "Plum, overgrown" rice: alternating tile/dwindle/grid layouts, frosted windows, floating-island Quickshell bar and a Vicinae launcher.

**Architecture:**
- **System:** nixpkgs' `programs.mango` provides the session. Home Manager writes `~/.config/mango/config.conf` from a static file in `modules/mango/`.
- **Shell:** a new Quickshell config `qs -c mango` talks to the compositor only through `mmsg` (JSON). It copies the shared feature files in from `modules/shell` at build time, as Umbriel's shell did.
- **Umbriel removal:** every file niri still needs moves into `modules/shell` first; everything else is deleted.

**Tech Stack:** NixOS unstable, Home Manager, mangowc 0.18.2 (`mango`, `mmsg`), Quickshell (QML/JS), Vicinae 0.29.2, bash and node tests (`tests/lib.sh`).

**Spec:** `docs/superpowers/specs/2026-12-15-mango-rice-design.md`

## Global Constraints

- **Palette.** Every colour in the mango config, shell, Vicinae theme and terminal stack comes from this set and no other:

  | Name | Hex |
  |---|---|
  | bg | `#171216` |
  | surface | `#1f181d` |
  | line | `#3a2d36` |
  | faint | `#6b5563` |
  | muted | `#a8939f` |
  | text | `#f2e4e1` |
  | rose | `#e8a0b4` |
  | lichen | `#a8c47a` |

  Mango's config takes these as `0xRRGGBBAA`.
- **Layouts.** Only `tile`, `dwindle` and `grid`:
  - tags 1–9 start at tile, dwindle, grid, tile, dwindle, grid, …;
  - `circle_layout=tile,dwindle,grid` (verified on 0.18.2: `switch_layout` then cycles T→DW→G→T);
  - Mod+Tab runs `switch_layout`, and Super+grave runs `toggleoverview`.
- **Layout symbols in `mmsg`:** `T` = tile (glyph ▥), `DW` = dwindle (◩), `G` = grid (▦).
- **Never run sudo or `nh os switch`.** The user switches.
- **Never kill or restart the live `qs -c rice`.** Test shells from a scratch copy for a few seconds under `dbus-run-session -- qs -p <copy>`.
- **Shell CPU.** Capped Timers at 5–10 Hz while idle, and no always-on FrameAnimation.
- **No session-wide environment.** Nothing mango-specific goes to the systemd user manager, and Vicinae has no systemd unit (`programs.vicinae.systemd.enable = false`). Mango's `exec_once` starts it.
- **Leave the user's uncommitted edits alone:** the Tailscale block in `configuration.nix` and the Flatpak line in `modules/gaming/default.nix`. Never `git add` those two files wholesale; use `git add -p` for your own hunks.
- **Plain JS loops in `.pragma library` files:** Qt's JS engine lacks some newer array methods.
- **Headless mango for tests:**

  ```
  env -u WAYLAND_DISPLAY -u MANGO_INSTANCE_SIGNATURE WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman \
    timeout 10 mango -c <config> -s "<script>"
  ```

  The monitor is `HEADLESS-1`, and `mmsg` works inside the `-s` script.

## Verified `mmsg` facts (0.18.2)

- `mmsg get all-tags` / `watch all-tags` returns `{"all_tags":[{"monitor":"eDP-1","tags":[{"index":1,"is_active":true,"is_urgent":false,"layout":"T","client_count":0},…]}]}`. The watch stream gives one full snapshot per line.
- `mmsg watch focusing-client` returns a client object, or `{"error":"no focused client"}`. Clients have `id`, `appid`, `title`, `monitor`, `tags:[n]`, `is_focused`, `is_fullscreen`, `is_visible`, `is_minimized`, etc.
- `mmsg dispatch view,N,0` focuses a tag. `dispatch switch_layout`, `dispatch setlayout,grid`, `dispatch toggleoverview` and `dispatch quit` all exist.
- `MANGO_INSTANCE_SIGNATURE` (the socket path) is set inside mango. That's how scripts detect the session.
- Mango supports `zwlr_output_power_management_v1`, so `wlopm --off '*'` / `--on '*'` handles DPMS.

## Review Focus

1. **Screen stays dark after DPMS on mango.** Mango doesn't wake outputs on input the way niri does. The 600 s swayidle timeout gets `resumeCommand = rice-dpms on`, and `rice-dpms on` runs `wlopm --on '*'` under mango and stays a no-op on niri. Owned by Task 2 (tests `test_dpms_on_mango`, `test_dpms_on_is_a_no_op_on_niri`).
2. **Vicinae or mango env leaking into niri.** There must be no `vicinae` systemd user service and no mango entry in `home.sessionVariables`. Owned by Task 5 (`test_vicinae_only_in_mango`).
3. **The `mmsg watch` stream dies** (mango reloads, or the shell starts before IPC is up). `Mango.qml` restarts the stream after 1 s, as `UmbrielIpc.qml` did, and the parser ignores `{"error":…}` lines. Owned by Task 6 (`ignores_error_lines`).
4. **An external monitor is plugged in.** The pods live on one screen and show that monitor's tags only. Owned by Task 6 (`keeps_only_the_monitor`, `unknown_monitor_is_empty`).
5. **A fullscreen game.** The pods hide while the focused client is fullscreen and visible, except for critical notifications. Owned by Task 6 (`fullscreen_only_when_focused_and_visible`) and Task 8 (the visible binding).

---

### Task 1: Move niri's shared raven, season and boot art out of `modules/umbriel`

niri's bar (`RICE_MASCOT=raven`, the seasons) and the Plymouth theme read files from `modules/umbriel`. They must live in `modules/shell` before Umbriel can go.

**Files:**
- Move (`git mv`) to `modules/shell/`: `RavenBody.qml`, `RavenLife.qml`, `raven-mood.js`, `season.js`, `Season.qml`, `SeasonField.qml`, `SeasonTrinkets.qml` from `modules/umbriel/shell/`.
- Move: `modules/umbriel/raven-art/` → `modules/shell/raven-art/`.
- Modify: `modules/shell/default.nix` (drop the seven `cp ${../umbriel/shell/…}` lines; the files are now in `./`. Fix the comment.)
- Modify: `modules/boot/default.nix:27` (`../shell/raven-art/art.svg`), `modules/boot/theme/rice-pond.script:4` and `modules/boot/make-plymouth-art.py` (path comments).
- Modify: `modules/shell/raven-art/gen-qml.js` (and `RavenBody.qml.in`) wherever they write to or read from `modules/umbriel`.
- Modify tests to the new paths: `tests/night-test.js`, `tests/raven-mood-test.js`, `tests/season-test.js`, `tests/raven-interface-test.sh`. The raven interface test now has one user, `modules/shell/Raven.qml`; drop `test_umbriel_raven_uses_only_declared_properties`.

**Interfaces:**
- Produces: the same file names, now at `modules/shell/*`. The niri shell's files are unchanged in content.

- [ ] **Step 1:** `git mv` the files listed above.
- [ ] **Step 2:** Run the moved tests before fixing paths: `nix run nixpkgs#nodejs -- tests/night-test.js`. It should FAIL with ENOENT on `modules/umbriel/shell/raven-mood.js`.
- [ ] **Step 3:** Update the paths in the four tests, in `modules/shell/default.nix`, in `modules/boot` and in `raven-art/`.
- [ ] **Step 4:** Run `for t in night raven-mood season; do nix run nixpkgs#nodejs -- tests/$t-test.js; done; bash tests/raven-interface-test.sh`. Everything should PASS.
- [ ] **Step 5:** Run `nix build --no-link .#nixosConfigurations.nixos.config.home-manager.users.Zaion.xdg.configFile.\"quickshell/rice\".source .#nixosConfigurations.nixos.config.boot.plymouth.themePackages`. Both should build. (If the themePackages attr path differs, build `system.build.toplevel` with `--dry-run` and check that the eval succeeds.)
- [ ] **Step 6:** Commit with `git commit -m "shell: own the raven, seasons and raven art (were under umbriel)"`, staging only the files in this task.

### Task 2: Teach `rice-dpms` and `rice-menu` about mango

**Files:**
- Modify: `modules/lock/rice-dpms.sh`, `modules/lock/default.nix` (runtimeInputs: replace `osConfig.programs.umbriel.package` with `pkgs.wlopm`, and add `resumeCommand = "${rice-dpms}/bin/rice-dpms on"` to the 600 s timeout; fix the comments).
- Modify: `modules/rofi/rice-menu.sh` (the "Log out" branch).
- Test: `tests/rice-dpms-test.sh`, `tests/rice-menu-test.sh`.

**Interfaces:**
- Produces:
  - `rice-dpms off|on`: if `MANGO_INSTANCE_SIGNATURE` is set, run `wlopm --off '*'` / `wlopm --on '*'`; otherwise use niri as today.
  - Log out: if `MANGO_INSTANCE_SIGNATURE` is set, run `mmsg dispatch quit`; otherwise use niri.

- [ ] **Step 1: Replace the Umbriel tests with mango ones.**
  - In `tests/rice-dpms-test.sh`:
    - `test_dpms_off_mango`: with `MANGO_INSTANCE_SIGNATURE=/x`, `off` calls exactly `wlopm --off *`;
    - `test_dpms_on_mango`: `on` calls exactly `wlopm --on *`;
    - keep the niri tests, with `env -u MANGO_INSTANCE_SIGNATURE`;
    - stub `wlopm` and `niri`, and stop stubbing `umbriel`.
  - In `tests/rice-menu-test.sh`:
    - `test_logout_mango`: `MANGO_INSTANCE_SIGNATURE=/x`, choice "Log out" → `grep -qx 'mmsg dispatch quit'` and no `^niri` line;
    - `test_logout_niri` uses `env -u MANGO_INSTANCE_SIGNATURE`;
    - stub `mmsg` in place of `umbriel`.
- [ ] **Step 2:** Run `bash tests/rice-dpms-test.sh; bash tests/rice-menu-test.sh`. The new mango tests should FAIL.
- [ ] **Step 3:** Change the two scripts. Remove every `UMBRIEL_SOCKET` reference.
- [ ] **Step 4:** Run both tests again. They should PASS.
- [ ] **Step 5:** Commit with `git commit -m "lock, menu: mango branches for dpms and log out"`.

### Task 3: Mango compositor config ("Plum, overgrown", frosted, alternating layouts)

**Files:**
- Create: `modules/mango/default.nix` (Home Manager; for now it only writes `xdg.configFile."mango/config.conf".source = ./config.conf;`).
- Create: `modules/mango/config.conf`.
- Modify: `modules/home.nix` (add `./mango`, keeping `./umbriel` until Task 4).
- Modify: `configuration.nix` (add `programs.mango.enable = true;` next to `programs.niri.enable`, with a one-line comment. Use `git add -p`.)
- Create test: `tests/mango-config-test.sh`.

**Interfaces:**
- Produces:
  - `~/.config/mango/config.conf`.
  - The `exec_once` lines that Tasks 5 and 6 extend: `exec_once=qs -c mango`, `exec_once=kdeconnectd`, `exec_once=wl-paste --watch cliphist store`, `exec_once=vicinae server` (added in Task 5).
  - Layer namespaces that get blur and the zoom animation through `layer_rule`: `mango-pod`, `mango-picker`, `vicinae`.

**config.conf contents** (the values are pinned by the spec; mango's key syntax comes from its default `etc/mango/config.conf`):
- Frost:
  - `blur=1`, `blur_layer=1`, `blur_optimized=1`, `blur_params_radius=6`, `blur_params_num_passes=2`;
  - `focused_opacity=0.96`, `unfocused_opacity=0.84`;
  - `shadows=1`, `layer_shadows=1`, `shadow_only_floating=0`, `shadows_size=16`, `shadows_blur=22`, `shadows_position_y=4`, `shadows_color=0x0000009a`.
- Shape:
  - `border_px=2`, `border_radius=12`;
  - `gap_inner_horizontal=10`, `gap_inner_vertical=10`, `gap_outer_horizontal=10`, `gap_outer_vertical=10`;
  - `overview_gap_inner=10`, `overview_gap_outer=40`.
- Colour:
  - `root_color=0x171216ff`, `border_color=0x3a2d36ff`, `focus_color=0xa8c47aff`;
  - `urgent_color=0xe8a0b4ff`, `maximized_screen_color=0xa8c47aff`, `drop_color=0xa8c47a55`, `split_color=0xe8a0b4ff`;
  - `scratchpad_color=0x6b5563ff`, `global_color=0xe8a0b4ff`, `overlay_color=0xa8939fff`.
- Motion (gentle):
  - `animation_type_open=zoom`, `animation_type_close=zoom`, `zoom_initial_ratio=0.85`, `animation_fade_in=1`, `animation_fade_out=1`;
  - `animation_duration_open=280`, `animation_duration_close=200`, `animation_duration_move=260`, `animation_duration_tag=300`;
  - keep the default curves.
- Layouts:
  - `circle_layout=tile,dwindle,grid`;
  - `tag_rule=id:N,layout_name:…` for N = 1…9, alternating tile/dwindle/grid.
- Input: copy the keyboard and touchpad intent from `modules/niri/input.kdl` (tap to click, natural scroll as niri has it, repeat rate/delay, `xkb_rules_layout=us`).
- Binds (mod = `SUPER`). Port every bind in `modules/umbriel/binds.nix` to mango functions, keeping the keys:
  - `Mod+1..9` → `view,N,0`;
  - `Mod+Ctrl+1..9` → `tag,N,0`;
  - `Mod+Q` → `killclient`;
  - `Mod+T` → the kitty launch from Task 5;
  - spawns via `spawn,<cmd>` (and `spawn_shell` where a pipeline is needed, such as screenshots).
  - Media and brightness keys run the same `wpctl` / `playerctl` / `brightnessctl` commands, as `bindl=` where mango offers locked binds; otherwise `bind=`.
  - Add `bind=SUPER,Tab,switch_layout` and `bind=SUPER,grave,toggleoverview`.
  - `Mod+Space` → `vicinae toggle` and `Mod+Ctrl+W` → `qs -c mango ipc call picker toggle` (both used in later tasks).
  - Drop any Umbriel action with no mango equivalent, and list it in a comment at the top of the binds section as `binds.nix` did.
- `layer_rule`s: zoom open/close and blur for the namespaces under Interfaces.
- Window rule: `windowrule=isfloating:1,width:1100,height:680,appid:mango-term` (check the exact key spelling with `mango -p`).

- [ ] **Step 1: Write `tests/mango-config-test.sh`** in the `tests/lib.sh` style, with these tests:
  - `test_config_parses`: `mango -c modules/mango/config.conf -p` exits 0 and prints no `ERROR`;
  - `test_layouts_alternate_and_cycle`: headless mango with the config and a `-s` script that prints the `layout` of tags 1–4 from `mmsg get tags HEADLESS-1`, then runs `dispatch switch_layout` three times, printing `layout_symbol` from `mmsg get monitor HEADLESS-1` after each one. Assert the output is `T DW G T` then `DW G T`;
  - `test_overview_and_tab_bound`: `grep -qx 'bind=SUPER,Tab,switch_layout'` and `grep -qx 'bind=SUPER,grave,toggleoverview'`;
  - `test_palette_only`: every `0x[0-9a-f]{6}` in the file is one of the eight palette colours or `000000`.
  - Mango comes from `nix build --no-link --print-out-paths nixpkgs#mangowc`.
- [ ] **Step 2:** Run `bash tests/mango-config-test.sh`. It should FAIL because there's no config yet.
- [ ] **Step 3:** Write `config.conf` and `modules/mango/default.nix`, and wire up `home.nix` and `configuration.nix`.
- [ ] **Step 4:** Run `bash tests/mango-config-test.sh`. It should PASS.
- [ ] **Step 5:** Commit with `git commit -m "mango: session and Plum compositor config, alternating layouts"`.

### Task 4: Remove Umbriel

**Files:**
- Move, to keep the generic logic and its history:
  - `modules/umbriel/shell/IslandQueue.js` → `modules/mango/shell/pod-queue.js`, with `tests/island-queue-test.js` → `tests/pod-queue-test.js` (fix the path and header);
  - `modules/umbriel/umbriel-wall.sh` → `modules/mango/mango-wall.sh`, with `tests/umbriel-wall-test.sh` → `tests/mango-wall-test.sh`. Rename the env vars and state dir from `UMBRIEL_*` / `~/.local/state/umbriel` to `MANGO_*` / `~/.local/state/mango`, and the wallpaper dir to `~/.local/share/wallpapers/mango`;
  - `modules/umbriel/shell/Brightness.qml` → `modules/mango/shell/Brightness.qml` (the OSD watcher).
- Delete:
  - `modules/umbriel/` (everything left);
  - the tests `fuzzy`, `wall-cover`, `serpent-spine`, `umbriel-state`, `venom`;
  - the `test_umbriel_*` functions in `tests/config-test.sh` and their entries in its run list;
  - `docs/UMBRIEL-CHECKLIST.md`.
- Modify:
  - `flake.nix`: drop the `umbriel` and `xdg-desktop-portal-umbriel` inputs, and set the description to "niri with a custom Quickshell rice, plus a mango session";
  - `nix flake lock` to prune `flake.lock`. Don't update other inputs; use `nix flake lock`, not `update`;
  - `configuration.nix`: drop the `inputs.umbriel.nixosModules.default` import and the `programs.umbriel` block. Fix the comments at lines about 163 and 252 to say mango. Use `git add -p`;
  - `modules/home.nix`: drop `./umbriel`;
  - comments that name Umbriel in `modules/shell/*.qml|js|sh`, `modules/theme`, `modules/terminal` (and `kitty.conf`), `modules/weather`, `modules/sddm/theme/Main.qml`, `modules/lock`, and README. Say "mango" or "both shells" as fits.

- [ ] **Step 1:** Run `bash tests/mango-wall-test.sh` after the move but before renaming. It should FAIL on the moved path or the env names.
- [ ] **Step 2:** Rename inside `mango-wall.sh` and its test. Then run `bash tests/mango-wall-test.sh && nix run nixpkgs#nodejs -- tests/pod-queue-test.js`. Both should PASS.
- [ ] **Step 3:** Delete and modify as listed.
- [ ] **Step 4:** Run `grep -rniI umbriel --exclude-dir=.git --exclude-dir=.superpowers --exclude-dir=docs/superpowers . | grep -v flake.lock`. There should be no output. Old specs and plans are history and keep their wording.
- [ ] **Step 5:** Run `nix build --no-link --dry-run .#nixosConfigurations.nixos.config.system.build.toplevel`. The eval should succeed. Then run `bash tests/config-test.sh`. It should PASS.
- [ ] **Step 6:** Commit with `git commit -m "Remove Umbriel: inputs, session, shell, tests and docs"`.

### Task 5: Terminal stack and Vicinae in Plum

**Files:**
- Create: `modules/mango/term/kitty.conf`, `term/starship.toml`, `term/kew.conf`, `term/cava.conf`. Base them on the structure of niri's `modules/terminal/kitty.conf` and the deleted Umbriel files (`git show $(git log -1 --format=%h --grep="Remove Umbriel")^:modules/umbriel/kitty-umbriel.conf`, etc.), recoloured to the palette:
  - kitty: background `#171216`, foreground `#f2e4e1`, cursor `#a8c47a`, selection `#3a2d36`, and 16 ANSI colours built from the palette;
  - `background_opacity 0.88`, so mango's blur shows through.
- Modify: `modules/mango/default.nix`:
  - `xdg.configFile."mango-term/…"` for the four files, and `"kew/themes/mango.theme"`;
  - `home.packages` = slurp, kitty, kew, cava, plus `mango-wall` (writeShellApplication as Umbriel's was);
  - `programs.vicinae = { enable = true; systemd.enable = false; themes.plum-overgrown = {…}; settings.theme.dark.name = "plum-overgrown"; }`. The theme follows the format of `share/vicinae/themes/rose-pine-moon.toml`:
    - core: background `#171216`, foreground `#f2e4e1`, secondary_background `#1f181d`, border `#3a2d36`, accent `#a8c47a`;
    - list selection: background `#3a2d36`, secondary_background `#6b5563`;
    - accents mapped from rose and lichen.
- Modify: `modules/mango/config.conf`:
  - `exec_once=vicinae server`;
  - `Mod+T` → `spawn_shell,env STARSHIP_CONFIG=$HOME/.config/mango-term/starship.toml kitty --class mango-term --config $HOME/.config/mango-term/kitty.conf`.
- Test: `tests/config-test.sh` (new mango tests).

- [ ] **Step 1: Add tests to `tests/config-test.sh`** and add them to its run list:
  - `test_mango_starship_only_on_its_own_terminals`: `home.sessionVariables` has no `STARSHIP_CONFIG`, and the config.conf source contains `kitty --class mango-term --config`;
  - `test_vicinae_only_in_mango`: `hm_eval systemd.user.services --apply 'builtins.attrNames'` has no `vicinae`, and config.conf contains `exec_once=vicinae server`;
  - `test_vicinae_is_plum`: `hm_eval 'programs.vicinae.themes."plum-overgrown".colors.core.accent'` is `"#a8c47a"`;
  - `test_mango_kitty_is_plum`: the `mango-term/kitty.conf` source contains `background           #171216` (match the column alignment you write).
- [ ] **Step 2:** Run `bash tests/config-test.sh`. The new tests should FAIL.
- [ ] **Step 3:** Implement.
- [ ] **Step 4:** Run `bash tests/config-test.sh && bash tests/mango-config-test.sh`. Both should PASS.
- [ ] **Step 5:** Commit with `git commit -m "mango: Plum terminal stack and Vicinae launcher"`.

### Task 6: Shell IPC: `mango-state.js` and `Mango.qml`

**Files:**
- Create: `modules/mango/shell/mango-state.js` (`.pragma library`).
- Create: `modules/mango/shell/Mango.qml` (`pragma Singleton`, modelled on the deleted `UmbrielIpc.qml`; see `git show $(git log -1 --format=%h --grep="Remove Umbriel")^:modules/umbriel/shell/UmbrielIpc.qml`).
- Test: `tests/mango-state-test.js` (vm-context style, as `tests/umbriel-state-test.js` was).

**Interfaces:**
- Produces, in `mango-state.js`:
  - `tagsFor(allTags, monitor) -> [{index, active, occupied, urgent, layout}]`:
    - `allTags` is the parsed `all_tags` array;
    - returns only tags that are active or have `client_count > 0`, sorted by index;
    - `layout` is the raw symbol.
  - `glyph(symbol) -> string`: `"T"`→`"▥"`, `"DW"`→`"◩"`, `"G"`→`"▦"`, anything else → `"·"`.
  - `activeLayout(allTags, monitor) -> string`: the symbol of the first active tag on that monitor, or `""`.
  - `fullscreen(client) -> bool`: true only if `client` is an object with `is_focused && is_fullscreen && is_visible && !is_minimized`.
  - `parse(line) -> object|null`: returns the JSON, or null for bad JSON or any object with an `error` key.
- Produces, in `Mango.qml`:
  - `property string monitor`: the name of `Quickshell.screens[0]`, overridable with env `MANGO_PANEL`;
  - `readonly property var tags` (from `tagsFor`), `readonly property string layoutGlyph`, `readonly property bool fullscreen`, `readonly property string focusedTitle`;
  - `function focusTag(index)` → `mmsg dispatch view,<index>,0`;
  - `function cycleLayout()` → `mmsg dispatch switch_layout`;
  - two `Process`es, `mmsg watch all-tags` and `mmsg watch focusing-client`, each with a `SplitParser` going through `parse()` and a 1 s restart Timer when not running.

- [ ] **Step 1: Write `tests/mango-state-test.js`** with these tests:
  - `keeps_only_the_monitor`;
  - `hides_empty_inactive_tags` (an inactive tag with `client_count:0` is dropped; an active empty tag is kept);
  - `sorts_by_index`;
  - `unknown_monitor_is_empty`;
  - `glyphs` (T/DW/G/unknown);
  - `active_layout_of_monitor`;
  - `fullscreen_only_when_focused_and_visible` (four cases: not focused, not visible, minimized, and the true case);
  - `ignores_error_lines` (`parse('{"error":"no focused client"}') === null`, `parse("garbage") === null`);
  - `fullscreen_of_null_is_false`.
  - Fixtures use the exact JSON shapes under "Verified `mmsg` facts".
- [ ] **Step 2:** Run `nix run nixpkgs#nodejs -- tests/mango-state-test.js`. It should FAIL because the file is missing.
- [ ] **Step 3:** Implement `mango-state.js`, then `Mango.qml`.
- [ ] **Step 4:** Run the test again. It should PASS. Then smoke-test `Mango.qml` with headless mango: a `-s` script runs `qs -p <copy of modules/mango/shell with a test shell.qml that prints Mango.tags and layoutGlyph on change>` for 3 s while `mmsg dispatch view,2,0` fires. The printed glyph should go ▥ → ◩.
- [ ] **Step 5:** Commit with `git commit -m "mango shell: mmsg state and IPC singleton"`.

### Task 7: Shell: palette, wallpaper, side pods and picker

**Files:**
- Create in `modules/mango/shell/`:
  - `Palette.qml` (Singleton with the eight colours, plus `radius: 12`, `podHeight: 30`, `gap: 10`);
  - `Background.qml` (a WlrLayershell background layer, namespace `mango-background`, showing the image from `mango-wall`'s state file, and running `mango-wall set <default>` when it's empty, as Umbriel's Background did);
  - `TagsPod.qml` (left pod: a dot per `Mango.tags`. The active one is a 16 px lichen pill, ones with windows are rose dots, urgent ones are a rose ring. Click → `Mango.focusTag`. Then the `Mango.layoutGlyph` in lichen; clicking it runs `Mango.cycleLayout()`);
  - `StatusPod.qml` (right pod: the shared `Weather`, `Phone`, `Fan`, `Game` and `Focus` chips, battery, and a ⏻ that runs `rice-menu power`);
  - `Pod.qml` (the rounded surface: colour `Palette.surface` at alpha 0.82, a 1 px `Palette.line` border);
  - `Picker.qml` (a wallpaper grid on an overlay layer, namespace `mango-picker`, rows from `mango-wall list`, picking runs `mango-wall set ID`, with an `IpcHandler` target `picker` and `toggle()`);
  - `shell.qml`.
- Create: `modules/mango/walls.nix`, an attrset of about 8 wallhaven files (name → sha256) in plum, rose and moss moods. Pin each hash with `nix-prefetch-url`, and give each a mood comment, as Umbriel's list had.
- Modify: `modules/mango/default.nix`:
  - the shell derivation (copy of Umbriel's: `cleanSourceWith` over `./shell`, then `cp` of `../shell/{Phone.qml,phone.js,Weather.qml,weather.js,Sound.qml,sound.js,Focus.qml,focus.js,Fan.qml,power.js,Game.qml,game.js}`);
  - `xdg.configFile."quickshell/mango".source`;
  - the wallpaper `home.file`s;
  - `home.activation.restartMangoShell`: if the shell store path changed, for each `$XDG_RUNTIME_DIR/mango-*.sock` that answers `MANGO_INSTANCE_SIGNATURE=$sock mmsg get version`, run `qs kill -c mango` and then `MANGO_INSTANCE_SIGNATURE=$sock mmsg dispatch spawn,qs -c mango`, then break.

**Interfaces:**
- Consumes: `Mango` (Task 6), `mango-wall list|set` (Task 4), the shared chips' existing properties (read their headers in `modules/shell`).
- Produces: `shell.qml` holds `Background`, `TagsPod` (anchored top-left), `CentrePod` (Task 8, add the line then), `StatusPod` (top-right) and `Picker`, all on `Mango.monitor`'s screen. The pods are `PanelWindow`s with namespace `mango-pod` and an exclusive zone of `podHeight + gap` on the top edge. One pod reserves the zone; the others use `ExclusionMode.Ignore`.

- [ ] **Step 1:** Add `test_mango_shell_restarts_on_switch` to `tests/config-test.sh` (`home.activation.restartMangoShell.data` contains `qs kill -c mango`) and `test_mango_shell_has_shared_chips` (the built `quickshell/mango` source has `Weather.qml`, `Phone.qml`, `Focus.qml`, `Game.qml` and `Fan.qml`). Run both; they should FAIL.
- [ ] **Step 2:** Implement the files.
- [ ] **Step 3:** Run `bash tests/config-test.sh`. It should PASS. Then load-test under headless mango: a `-s` script runs `dbus-run-session -- qs -p <built shell path>` for 4 s. Its log should have no QML `ReferenceError` / `TypeError` / "is not a type", and `mmsg get all-layers` should list `mango-pod` and `mango-background`.
- [ ] **Step 4:** Commit with `git commit -m "mango shell: Plum pods, wallpaper and picker"`.

### Task 8: Centre pod: clock, music, notifications and OSD

**Files:**
- Create: `modules/mango/shell/CentrePod.qml`.
- Modify: `modules/mango/shell/pod-queue.js` (moved in Task 4) only if a test demands it.
- Modify: `modules/mango/shell/shell.qml` (add `CentrePod`).

**Interfaces:**
- Consumes:
  - `pod-queue.js` (`initial()`, the event reducer and `HOLD`, exactly as in the moved file; read its header);
  - `Brightness.qml`, `Focus.qml` / `focus.js` (`route`, `hold`, and the summary line when focus ends), `Sound.qml`;
  - Mpris and Pipewire (default sink volume/mute) for music and OSD.
- Produces: the session's notification server (`NotificationServer`, as the deleted `Island.qml` did; see `git show $(git log -1 --format=%h --grep="Remove Umbriel")^:modules/umbriel/shell/Island.qml`).
  - The resting pod shows `ddd d · HH:mm` and, while something plays, the track title in rose.
  - In `notify` view it grows down to a 360 px card with the app icon, summary and body, coloured lichen for normal and rose for critical.
  - In `osd` view it shows a glyph and a lichen bar.
  - Size changes animate with a spring of about 250 ms.
  - `visible: !Mango.fullscreen || critical`.
  - It runs a Timer only while a non-clock view is up, plus a 1 Hz clock Timer.
  - While Focus/Game is calm, only critical notices show, and the rest go through `focus.js` as on Umbriel.

- [ ] **Step 1:** Add tests to `tests/pod-queue-test.js` only for behaviour the centre pod relies on that the moved suite doesn't already cover. Run them; any new test should FAIL if the queue lacks that behaviour, otherwise PASS. Don't change the queue without a failing test.
- [ ] **Step 2:** Implement `CentrePod.qml`.
- [ ] **Step 3:** Headless check: under headless mango, `dbus-run-session` starts the shell copy and sends `busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications Notify susssasa{sv}i test 0 "" "Hello" "body" 0 0 5000`. The call should return an id, and the shell log should show no errors. (No notify-send on PATH; busctl is the fallback.)
- [ ] **Step 4:** Commit with `git commit -m "mango shell: centre pod with clock, music, notifications and OSD"`.

### Task 9: Docs and the hand-off checklist

**Files:**
- Modify: `README.md` (session list, the module table row `modules/mango`, the tests line), and `docs/RICE.md` (replace the Umbriel sections with mango: binds table including Mod+Tab and Super+`, Vicinae, wallpaper picker, the test commands list).
- Create: `docs/MANGO-CHECKLIST.md`, the after-switch checks for the user:
  - pick "mango" in SDDM;
  - layouts per tag and the Mod+Tab cycle;
  - the overview;
  - blur and opacity feel;
  - pods and centre-pod notifications;
  - Vicinae on Mod+Space;
  - wallpaper picker;
  - lock at 5 min and screen off and back on at 10 min;
  - screenshots and screenshare through the portal;
  - niri still has its raven (`RICE_MASCOT=raven`) and boot splash;
  - optional cleanup: `rm -r ~/.local/state/umbriel ~/.local/share/wallpapers/umbriel ~/.config/umbriel*`.

- [ ] **Step 1:** Write the docs.
- [ ] **Step 2:** Run the full suite: `for t in tests/*-test.sh; do bash "$t" || echo "FAIL $t"; done; for t in tests/*-test.js; do nix run nixpkgs#nodejs -- "$t" || echo "FAIL $t"; done`. There should be no `FAIL` lines. Then run `nix build --no-link .#nixosConfigurations.nixos.config.system.build.toplevel`, which should succeed.
- [ ] **Step 3:** Commit with `git commit -m "docs: mango session, checklist"`.
