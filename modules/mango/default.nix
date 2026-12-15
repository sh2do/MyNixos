# mango session config (Home Manager). mango reads $HOME/.config/mango, which
# is where this lands. The compositor itself is programs.mango in
# configuration.nix.
{ pkgs, ... }:

let
  mango-wall = pkgs.writeShellApplication {
    name = "mango-wall";
    runtimeInputs = with pkgs; [ coreutils findutils gnused gnugrep ];
    text = builtins.readFile ./mango-wall.sh;
  };
in
{
  xdg.configFile."mango/config.conf".source = ./config.conf;

  # slurp: the region screenshot bind (grim and wl-copy are already installed).
  home.packages = [ pkgs.slurp pkgs.kitty pkgs.kew pkgs.cava mango-wall ];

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
