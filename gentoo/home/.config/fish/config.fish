# fish on Gentoo. Mirrors programs.fish in sh2do/MyNixos configuration.nix,
# with the NixOS-only bits (nh, nix-your-shell) swapped for Portage.

fish_add_path -g ~/.local/bin

if status is-interactive
    set -g fish_greeting
    rice_first_fetch

    # Abbreviations (expand as you type)
    abbr -a g git
    abbr -a gs git status
    abbr -a gc git commit
    abbr -a gp git push
    abbr -a lg lazygit
    abbr -a v nvim
    abbr -a ff fastfetch
    # Portage stand-ins for nh os switch
    abbr -a update 'sudo emerge --sync && sudo emerge --ask --update --deep --newuse @world'
    abbr -a rebuild 'sudo emerge --ask --update --deep --newuse @world'
    abbr -a clean 'sudo emerge --ask --depclean'
    abbr -a ei 'sudo emerge --ask'
    abbr -a es 'emerge --search'
    abbr -a eu 'sudo emerge --ask --unmerge'

    # Aliases
    alias ls 'eza --icons=auto'
    alias ll 'eza -l --icons=auto --git'
    alias cat bat

    # Tools
    # forge-wall (matugen) writes a wallpaper-coloured starship config; the
    # static Forge one in ~/.config/starship.toml is the fallback.
    test -f ~/.cache/forge/starship.toml; and set -gx STARSHIP_CONFIG ~/.cache/forge/starship.toml
    command -q starship; and starship init fish | source
    command -q zoxide; and zoxide init fish | source
    command -q direnv; and direnv hook fish | source
    command -q fzf; and fzf --fish | source
end
