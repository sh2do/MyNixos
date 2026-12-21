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

# Mango terminal stack and launcher (modules/mango): Plum, and only in mango.
test_mango_starship_only_on_its_own_terminals() {
  assert_eq "$(hm_eval home.sessionVariables --apply 'v: v ? STARSHIP_CONFIG')" 'false'
  assert_contains "$(cat "$FLAKE/modules/mango/config.conf")" "kitty --class mango-term --config"
}

test_vicinae_only_in_mango() {
  assert_eq "$(hm_eval systemd.user.services --apply 'builtins.attrNames' | jq -r 'map(select(test("vicinae"))) | length')" '0'
  assert_contains "$(cat "$FLAKE/modules/mango/config.conf")" "exec_once=vicinae server"
}

test_vicinae_is_plum() {
  assert_eq "$(hm_eval 'programs.vicinae.themes."plum-overgrown".colors.core.accent')" '"#a8c47a"'
  assert_eq "$(hm_eval 'programs.vicinae.settings.theme.dark.name')" '"plum-overgrown"'
}

test_mango_kitty_is_plum() {
  local k
  k=$(cat "$(hm_eval 'xdg.configFile."mango-term/kitty.conf".source' | jq -r .)")
  assert_contains "$k" "background           #171216"
  assert_contains "$k" "background_opacity 0.88"
}

# The mango shell (modules/mango/shell): a switch restarts it inside a live
# mango session, and the chips shared with niri's bar are copied in.
test_mango_shell_restarts_on_switch() {
  assert_contains "$(hm_eval home.activation.restartMangoShell.data | jq -r .)" "qs kill -c mango"
}

test_mango_shell_has_shared_chips() {
  local shell f
  shell=$(nix build --no-link --print-out-paths \
    "$FLAKE#nixosConfigurations.nixos.config.home-manager.users.Zaion.xdg.configFile.\"quickshell/mango\".source" 2>/dev/null)
  assert_contains "$shell" "/nix/store/"
  for f in Weather.qml Phone.qml Focus.qml Game.qml Fan.qml; do
    assert_eq "$([ -f "$shell/$f" ] && echo "$f")" "$f"
  done
}


for t in test_polkit_agent_runs_in_every_graphical_session test_look_is_declared test_leftovers_are_gone \
  test_menus_are_dripping_glass test_apps_follow_the_wallpaper; do
  run_test "$t"
done
run_test test_gaming_is_wired
for t in test_mango_starship_only_on_its_own_terminals test_vicinae_only_in_mango test_vicinae_is_plum test_mango_kitty_is_plum \
  test_mango_shell_restarts_on_switch test_mango_shell_has_shared_chips; do
  run_test "$t"
done
finish
