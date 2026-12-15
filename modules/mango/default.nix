# mango session config (Home Manager). mango reads $HOME/.config/mango, which
# is where this lands. The compositor itself is programs.mango in
# configuration.nix.
{
  xdg.configFile."mango/config.conf".source = ./config.conf;
}
