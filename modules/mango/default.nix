# mango session config (Home Manager). mango reads $HOME/.config/mango, which
# is where this lands. The compositor itself is programs.mango in
# configuration.nix.
{ lib, pkgs, ... }:

let
  mango-wall = pkgs.writeShellApplication {
    name = "mango-wall";
    runtimeInputs = with pkgs; [ coreutils findutils gnused gnugrep ];
    text = builtins.readFile ./mango-wall.sh;
  };

  wallhaven = name: hash: pkgs.fetchurl {
    url = "https://w.wallhaven.cc/full/${builtins.substring 0 2 name}/wallhaven-${name}";
    inherit hash;
  };

  # Plum, rose and moss (walls.nix). No rotation: the shell's picker chooses
  # one and mango-wall remembers it.
  walls = import ./walls.nix;

  # The shell's id -> file map (Background.qml, Picker.qml): "8g9kxk.jpg"
  # is id 8g9kxk, as mango-wall names them.
  wallsJson = pkgs.writeText "walls.json" (builtins.toJSON (lib.mapAttrs' (name: _:
    lib.nameValuePair (builtins.head (lib.splitString "." name)) name
  ) walls));

  # Features shared with niri's bar (modules/shell), copied in one by one so a
  # change elsewhere in that shell doesn't restart this one: the phone link,
  # the weather, sounds (Sound.qml asks raven-mood.js whether it's night),
  # focus mode, the power profile and fan boost, and GameMode.
  shared = [
    "Phone.qml" "phone.js" "Weather.qml" "weather.js" "Sound.qml" "sound.js" "raven-mood.js"
    "Focus.qml" "focus.js" "Fan.qml" "power.js" "Game.qml" "game.js"
  ];

  # The shell's QML, plus the shared features.
  shell = pkgs.runCommand "mango-shell" { } ''
    cp -r ${lib.cleanSourceWith {
      src = ./shell;
      filter = path: type: type == "directory" || lib.any (ext: lib.hasSuffix ext path) [ ".qml" ".js" ];
    }} $out
    chmod -R u+w $out
    cp ${wallsJson} $out/walls.json
    ${lib.concatMapStrings (f: "cp ${../shell + "/${f}"} $out/${f}\n") shared}
  '';
in
{
  xdg.configFile."mango/config.conf".source = ./config.conf;

  # Super+Shift+/ opens this in a floating terminal.
  xdg.configFile."mango/cheatsheet.md".source = ../../docs/MANGO-CHEATSHEET.md;

  # The Quickshell config "mango", started by config.conf's exec_once.
  xdg.configFile."quickshell/mango".source = shell;

  home.file = lib.mapAttrs' (name: hash:
    lib.nameValuePair ".local/share/wallpapers/mango/${name}" { source = wallhaven name hash; }
  ) walls;

  # A running shell keeps watching the old store path, so a switch never reaches
  # it (as with the niri bar, modules/shell/default.nix). Restart it inside the
  # live mango session when its files changed: the socket is mango-<pid>.sock,
  # and stale ones (left by nested test sessions) don't answer.
  home.activation.restartMangoShell = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    old=$(readlink -f "''${oldGenPath:-/nonexistent}/home-files/.config/quickshell/mango" || true)
    new=$(readlink -f "$newGenPath/home-files/.config/quickshell/mango")
    export XDG_RUNTIME_DIR=/run/user/$(id -u)
    if [ "$old" != "$new" ]; then
      for sock in "$XDG_RUNTIME_DIR"/mango-*.sock; do
        [ -S "$sock" ] || continue
        if MANGO_INSTANCE_SIGNATURE="$sock" ${pkgs.mangowc}/bin/mmsg get version >/dev/null 2>&1; then
          run ${pkgs.quickshell}/bin/qs kill -c mango >/dev/null 2>&1 || true
          run env MANGO_INSTANCE_SIGNATURE="$sock" ${pkgs.mangowc}/bin/mmsg dispatch "spawn,qs -c mango"
          break
        fi
      done
    fi
  '';

  # slurp: the region screenshot bind (grim and wl-copy are already installed).
  home.packages = [ pkgs.wlopm pkgs.slurp pkgs.kitty pkgs.kew pkgs.cava mango-wall ];

  # Plum terminal stack. kitty, starship and cava are only pointed at these
  # inside mango: STARSHIP_CONFIG is set on mango's own kitty launch (the Mod+T
  # bind), never session-wide, so a niri login keeps its matugen prompt. kew has
  # no path switch, so its theme sits in its own themes dir and is picked in kew.
  xdg.configFile."mango-term/kitty.conf".source = ./term/kitty.conf;
  xdg.configFile."mango-term/starship.toml".source = ./term/starship.toml;
  xdg.configFile."mango-term/kew.conf".source = ./term/kew.conf;
  xdg.configFile."mango-term/cava.conf".source = ./term/cava.conf;
  xdg.configFile."kew/themes/mango.theme".source = ./term/kew.conf;

  # Vicinae runs only in mango (exec_once=vicinae server), so no systemd unit.
  programs.vicinae = {
    enable = true;
    systemd.enable = false;
    themes.plum-overgrown = {
      meta = {
        version = 1;
        name = "Plum, overgrown";
        description = "Dark plum with rose and lichen";
        variant = "dark";
      };
      colors = {
        core = {
          background = "#171216";
          foreground = "#f2e4e1";
          secondary_background = "#1f181d";
          border = "#3a2d36";
          accent = "#a8c47a";
        };
        accents = {
          blue = "#a8939f"; # muted
          green = "#a8c47a"; # lichen
          magenta = "#e8a0b4"; # rose
          orange = "#e8a0b4"; # rose
          purple = "#a8939f"; # muted
          red = "#e8a0b4"; # rose
          yellow = "#a8c47a"; # lichen
          cyan = "#a8c47a"; # lichen
        };
        list.item.selection = {
          background = "#3a2d36";
          secondary_background = "#6b5563";
        };
      };
    };
    settings.theme.dark.name = "plum-overgrown";
  };
}
