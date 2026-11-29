#!/usr/bin/env bash
# Checks on the evaluated NixOS / Home Manager config (run: bash tests/config-test.sh).
# Slow-ish: every check is a `nix eval` of the flake.
cd "$(dirname "$0")/.." || exit 1
source tests/lib.sh
FLAKE=$PWD

# hm_eval ATTR [nix eval args...] — Home Manager option for Zaion, as JSON
hm_eval() { local a=$1; shift; nix eval --json "$FLAKE#nixosConfigurations.nixos.config.home-manager.users.Zaion.$a" "$@"; }
# sys_eval ATTR [nix eval args...] — NixOS option, as JSON
sys_eval() { local a=$1; shift; nix eval --json "$FLAKE#nixosConfigurations.nixos.config.$a" "$@"; }

test_polkit_agent_runs_in_every_graphical_session() {
  assert_eq "$(hm_eval systemd.user.services.polkit-agent.Install.WantedBy)" '["graphical-session.target"]'
  assert_contains "$(hm_eval systemd.user.services.polkit-agent.Service.ExecStart)" "polkit-gnome-authentication-agent-1"
}

test_look_is_declared() {
  assert_eq "$(hm_eval home.pointerCursor.name)" '"Bibata-Modern-Classic"'
  assert_eq "$(hm_eval home.pointerCursor.size)" '24'
  assert_eq "$(hm_eval gtk.iconTheme.name)" '"Papirus-Dark"'
  assert_eq "$(hm_eval gtk.theme.name)" '"adw-gtk3-dark"'
  assert_eq "$(hm_eval gtk.font.name)" '"Rubik"'
  assert_eq "$(sys_eval services.displayManager.sddm.settings.Theme.CursorTheme)" '"Bibata-Modern-Classic"'
  assert_eq "$(sys_eval environment.systemPackages --apply 'ps: builtins.any (p: (p.pname or "") == "nwg-look") ps')" 'false'
  # matugen owns gtk.css (modules/theme), so Home Manager must not write it
  local files
  files=$(hm_eval xdg.configFile --apply builtins.attrNames)
  if grep -qE '"gtk-[34]\.0/gtk\.css"' <<<"$files"; then
    echo "    Home Manager writes gtk.css"
    return 1
  fi
}

test_leftovers_are_gone() {
  assert_eq "$(sys_eval environment.systemPackages --apply 'ps: builtins.any (p: builtins.elem (p.pname or "") [ "zsh" "fetch" ]) ps')" 'false'
  assert_eq "$(git -C "$FLAKE" ls-files Configs)" ''
  [ ! -e "$FLAKE/dotfiles/ghostty/themes/dankcolors" ]
}

# Umbriel publishes `environment` to the systemd user manager, which outlives the
# session: anything set there leaks into a niri login that follows.
test_umbriel_starship_only_on_its_own_terminals() {
  local env bind
  env=$(hm_eval programs.umbriel.settings --apply 's: (s.environment or {}).STARSHIP_CONFIG or null')
  assert_eq "$env" 'null'
  bind=$(hm_eval programs.umbriel.settings.keybinds --apply 'b: builtins.toJSON b."Mod+T"')
  assert_contains "$bind" "STARSHIP_CONFIG="
  assert_contains "$bind" "kitty --class umbriel-term --config"
  local launcher
  launcher=$(cat "$FLAKE/modules/umbriel/shell/Launcher.qml")
  assert_contains "$launcher" "STARSHIP_CONFIG="
  assert_contains "$launcher" '"kitty", "--class", "umbriel-term"'
}

# Umbriel's kitty floats at the size niri gives foot (modules/niri/rules.kdl).
test_umbriel_terminal_floats_like_foot() {
  assert_eq "$(hm_eval programs.umbriel.settings.window_rule --apply 'rs: builtins.filter (r: r.match.app_id == "^umbriel-term$") rs')" \
    '[{"default_floating":true,"default_floating_size_px":{"height":680,"width":1100},"match":{"app_id":"^umbriel-term$"}}]'
  assert_contains "$(hm_eval 'xdg.configFile."umbriel-term/kitty.conf".source' | jq -r . | xargs cat)" "background           #0a0b0e"
}

# Every window opens and closes through the ink shaders, at about 380 and 260 ms.
test_umbriel_windows_bleed_like_ink() {
  assert_eq "$(hm_eval programs.umbriel.settings.animation --apply 'a: [ a.windows_in.effect a.windows_in.duration_ms a.windows_out.effect a.windows_out.duration_ms ]')" '["ink-in",380,"ink-out",260]'
  assert_eq "$(hm_eval programs.umbriel.settings.effects.preset --apply 'p: [ p.ink-in.shader p.ink-out.shader ]')" '["effects/ink-in.glsl","effects/ink-out.glsl"]'
  [ -f "$FLAKE/modules/umbriel/effects/ink-in.glsl" ] && [ -f "$FLAKE/modules/umbriel/effects/ink-out.glsl" ]
}

test_umbriel_keeps_clipboard_history() {
  assert_contains "$(hm_eval programs.umbriel.settings.general.autostart)" "wl-paste --watch cliphist store"
}

# Like the niri bar, the running Umbriel shell watches its old store path.
test_umbriel_shell_restarts_on_switch() {
  assert_contains "$(hm_eval home.activation.restartUmbrielShell.data)" "qs kill -c umbriel"
}

# The rofi glass: matugen renders the drips, rofi uses them, niri blurs behind rofi.
test_menus_are_dripping_glass() {
  local mg templates theme rules
  mg=$(hm_eval 'xdg.configFile."matugen/config.toml".source' | jq -r .)
  templates=$(hm_eval 'xdg.configFile."matugen/templates".source' | jq -r .)
  theme=$(hm_eval 'xdg.configFile."rofi/theme.rasi".source' | jq -r .)
  rules=$(hm_eval 'xdg.configFile."niri/rules.kdl".source' | jq -r .)
  local name
  for name in drips drip-row; do
    assert_contains "$(cat "$mg")" "[templates.$name]"
    assert_contains "$(cat "$mg")" 'rsvg-convert \"$HOME/.cache/rice/'"$name"'.svg\" -o \"$HOME/.cache/rice/'"$name"'.png\"'
    assert_contains "$(cat "$templates/$name.svg")" "{{colors.primary.default.hex}}"
    assert_contains "$(cat "$theme")" "~/.cache/rice/$name.png"
  done
  assert_contains "$(tr -s ' \n' ' ' < "$rules")" 'match namespace="^rofi$" geometry-corner-radius 16 background-effect { blur true }'
}

# App colours: Qt, Firefox, Discord (Vencord) and kitty follow the wallpaper.
test_apps_follow_the_wallpaper() {
  local mg qt6 kitty
  mg=$(cat "$(hm_eval 'xdg.configFile."matugen/config.toml".source' | jq -r .)")
  local name
  for name in qt5ct qt6ct kdeglobals firefox-chrome firefox-content vencord kitty; do
    assert_contains "$mg" "[templates.$name]"
  done
  assert_eq "$(sys_eval environment.sessionVariables.QT_QPA_PLATFORMTHEME)" '"qt5ct"'
  assert_eq "$(sys_eval qt.platformTheme)" '"qt5ct"'
  qt6=$(hm_eval 'xdg.configFile."qt6ct/qt6ct.conf".text' | jq -r .)
  assert_contains "$qt6" "color_scheme_path=/home/Zaion/.config/qt6ct/colors/rice.conf"
  assert_contains "$qt6" "custom_palette=true"
  assert_eq "$(sys_eval 'programs.firefox.preferences."toolkit.legacyUserProfileCustomizations.stylesheets"')" 'true'
  local discord
  discord=$(nix eval --impure --expr "let c = (builtins.getFlake \"$FLAKE\").nixosConfigurations.nixos; p = builtins.head (builtins.filter (p: (p.pname or \"\") == \"discord\") c.config.environment.systemPackages); in p.drvPath == (c.pkgs.discord.override { withVencord = true; }).drvPath")
  assert_eq "$discord" 'true'
  kitty=$(hm_eval 'xdg.configFile."kitty/kitty.conf".source' | jq -r . | xargs cat)
  assert_contains "$kitty" "include colors.conf"
}

# Gaming (modules/gaming): Vulkan games on the NVIDIA GPU through Steam's
# environment, gamemode's power scripts, MangoHud themed by matugen.
test_gaming_is_wired() {
  local steam profile ini mg templates
  steam=$(nix build --no-link --print-out-paths "$FLAKE#nixosConfigurations.nixos.config.programs.steam.package")
  profile=$(nix-store -qR "$steam" | grep -- '-fhsenv-profile$')
  assert_contains "$(cat "$profile/etc/profile")" "MESA_VK_DEVICE_SELECT=discrete"
  assert_contains "$(cat "$profile/etc/profile")" "MESA_VK_DEVICE_SELECT_FORCE_DEFAULT_DEVICE=1"
  ini=$(cat "$(sys_eval 'environment.etc."gamemode.ini".source' | jq -r .)")
  assert_contains "$ini" "renice=10"
  assert_contains "$ini" "rice-game-power start"
  assert_contains "$ini" "rice-game-power end"
  assert_eq "$(sys_eval hardware.nvidia.prime.offload.enable)" 'true'
  assert_eq "$(sys_eval programs.gamescope.enable)" 'true'
  mg=$(cat "$(hm_eval 'xdg.configFile."matugen/config.toml".source' | jq -r .)")
  assert_contains "$mg" "[templates.mangohud]"
  assert_contains "$mg" '~/.config/MangoHud/MangoHud.conf'
  templates=$(hm_eval 'xdg.configFile."matugen/templates".source' | jq -r .)
  assert_contains "$(cat "$templates/MangoHud.conf")" "toggle_hud=Shift_L+F12"
}

test_rescue_entry_is_declared() {
  assert_eq "$(sys_eval boot.loader.systemd-boot.extraFiles --apply 'f: builtins.sort builtins.lessThan (builtins.attrNames f)')" '["rescue/bzImage","rescue/initrd"]'
  local e; e=$(sys_eval 'boot.loader.systemd-boot.extraEntries."rescue.conf"')
  assert_contains "$e" "title NixOS rescue (RAM)"
  assert_contains "$e" "linux /rescue/bzImage"
  assert_contains "$e" "initrd /rescue/initrd"
  assert_contains "$e" "init=/nix/store/"
  assert_contains "$e" "sort-key z-rescue"
}

for t in test_polkit_agent_runs_in_every_graphical_session test_look_is_declared test_leftovers_are_gone \
  test_umbriel_starship_only_on_its_own_terminals test_umbriel_terminal_floats_like_foot test_umbriel_windows_bleed_like_ink test_umbriel_keeps_clipboard_history test_umbriel_shell_restarts_on_switch \
  test_menus_are_dripping_glass test_apps_follow_the_wallpaper; do
  run_test "$t"
done
run_test test_gaming_is_wired
run_test test_rescue_entry_is_declared
finish
