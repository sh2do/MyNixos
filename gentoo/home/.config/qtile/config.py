# qtile (Wayland) config for Gentoo.
# Keybinds follow the NixOS niri/Umbriel set (sh2do/MyNixos modules/umbriel/binds.nix)
# so muscle memory carries over. The stock config is in config.py.default-bak.

import importlib.util
import os
import subprocess

from libqtile import bar, hook, layout, qtile, widget
from libqtile.backend.wayland import InputConfig
from libqtile.config import Click, DropDown, Drag, Group, Key, Match, ScratchPad, Screen
from libqtile.lazy import lazy

import widgets as forge

mod = "mod4"
terminal = "kitty"
# rofi fills in {terminal} and {cmd} itself: Terminal=true apps open in kitty.
launcher = "rofi -show drun -show-icons -terminal kitty"
runner = "rofi -show run -terminal kitty"
shot_dir = "~/Pictures/Screenshots"
shot = 'f=' + shot_dir + '/$(date +%F_%H-%M-%S).png; mkdir -p ' + shot_dir + ' && grim {} "$f" && wl-copy < "$f"'


def sh(cmd):
    return lazy.spawn(cmd, shell=True)


def tui(cmd):
    # Open a terminal app (btop, nmtui, ...) in its own terminal window.
    return lazy.spawn(f"{terminal} -e {cmd}")


keys = [
    # Programs
    Key([mod], "t", lazy.spawn(terminal), desc="Terminal"),
    Key([mod], "Return", lazy.spawn(terminal), desc="Terminal"),
    Key([mod], "space", lazy.spawn(launcher), desc="App launcher"),
    Key([mod, "shift"], "space", lazy.spawn(runner),
        desc="Run a command (Shift+Enter in rofi runs it in a terminal)"),
    Key([mod], "d", lazy.spawn("firefox"), desc="Browser"),
    Key([mod], "n", tui("nvim"), desc="Neovim"),
    Key([mod], "b", tui("btop"), desc="btop"),
    Key([mod], "m", tui("kew"), desc="Music (kew)"),
    Key([mod, "shift"], "n", tui("nmtui"), desc="Wi-Fi (nmtui)"),
    Key([mod], "a", tui("pulsemixer"), desc="Audio mixer"),
    Key([mod, "mod1"], "l", lazy.spawn("swaylock -f -c 000000"), desc="Lock"),
    Key([mod, "mod1"], "w", lazy.spawn("forge-wall next"), desc="Next wallpaper"),
    Key([mod, "control"], "w", lazy.spawn("forge-wall pick"), desc="Pick wallpaper"),

    # Windows
    Key([mod], "q", lazy.window.kill(), desc="Close window"),
    Key([mod], "f", lazy.window.toggle_maximize(), desc="Maximize"),
    Key([mod, "shift"], "f", lazy.window.toggle_fullscreen(), desc="Fullscreen"),
    Key([mod], "v", lazy.window.toggle_floating(), desc="Floating"),
    Key([mod], "w", lazy.next_layout(), desc="Next layout"),
    Key([mod], "Tab", lazy.next_layout(), desc="Next layout"),

    # Focus (arrows and hjkl)
    *[Key([mod], k, getattr(lazy.layout, d)(), desc=f"Focus {d}")
      for keyset in (("Left", "Down", "Up", "Right"), ("h", "j", "k", "l"))
      for k, d in zip(keyset, ("left", "down", "up", "right"))],
    # Move
    *[Key([mod, "control"], k, getattr(lazy.layout, f"shuffle_{d}")(), desc=f"Move {d}")
      for keyset in (("Left", "Down", "Up", "Right"), ("h", "j", "k", "l"))
      for k, d in zip(keyset, ("left", "down", "up", "right"))],
    # Resize
    Key([mod], "minus", lazy.layout.shrink(), lazy.layout.shrink_main(), desc="Shrink"),
    Key([mod], "equal", lazy.layout.grow(), lazy.layout.grow_main(), desc="Grow"),
    Key([mod], "r", lazy.layout.normalize(), desc="Reset sizes"),

    # Monitors
    Key([mod, "shift"], "Left", lazy.prev_screen(), desc="Previous monitor"),
    Key([mod, "shift"], "Right", lazy.next_screen(), desc="Next monitor"),
    Key([mod, "shift"], "h", lazy.prev_screen(), desc="Previous monitor"),
    Key([mod, "shift"], "l", lazy.next_screen(), desc="Next monitor"),

    # Workspaces (next/previous)
    Key([mod], "Page_Down", lazy.screen.next_group(), desc="Next workspace"),
    Key([mod], "Page_Up", lazy.screen.prev_group(), desc="Previous workspace"),
    Key([mod], "u", lazy.screen.next_group(), desc="Next workspace"),
    Key([mod], "i", lazy.screen.prev_group(), desc="Previous workspace"),

    # Volume, media, brightness
    Key([], "XF86AudioRaiseVolume", lazy.spawn("wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.1+ -l 1.0")),
    Key([], "XF86AudioLowerVolume", lazy.spawn("wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.1-")),
    Key([], "XF86AudioMute", lazy.spawn("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")),
    Key([], "XF86AudioMicMute", lazy.spawn("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle")),
    Key([], "XF86AudioPlay", lazy.spawn("playerctl play-pause")),
    Key([], "XF86AudioStop", lazy.spawn("playerctl stop")),
    Key([], "XF86AudioPrev", lazy.spawn("playerctl previous")),
    Key([], "XF86AudioNext", lazy.spawn("playerctl next")),
    Key([], "XF86MonBrightnessUp", lazy.spawn("brightnessctl --class=backlight set +10%")),
    Key([], "XF86MonBrightnessDown", lazy.spawn("brightnessctl --class=backlight set 10%-")),

    # Screenshots: a region, or the whole screen
    Key([], "Print", sh(shot.format('-g "$(slurp)"'))),
    Key(["control"], "Print", sh(shot.format(""))),

    # Session
    Key([mod, "control"], "r", lazy.reload_config(), desc="Reload config"),
    Key([mod, "shift"], "e", lazy.shutdown(), desc="Quit qtile"),
    Key(["control", "mod1"], "Delete", lazy.shutdown(), desc="Quit qtile"),
    Key([mod, "shift"], "q", lazy.spawn("power-menu"), desc="Power menu"),
    # Drop-down versions of the terminal, btop and the mixer (ScratchPad below)
    Key([mod], "grave", lazy.group["scratch"].dropdown_toggle("term"), desc="Drop-down terminal"),
    Key([mod, "shift"], "b", lazy.group["scratch"].dropdown_toggle("btop"), desc="Drop-down btop"),
    Key([mod, "shift"], "a", lazy.group["scratch"].dropdown_toggle("mixer"), desc="Drop-down mixer"),
    Key([mod, "shift"], "slash", sh(
        "qtile cmd-obj -o cmd -f display_kb | rofi -dmenu -i -p keys > /dev/null"), desc="Show keybinds"),
]

# Switch to another TTY (Ctrl+Alt+F1..F12) on Wayland.
for vt in range(1, 13):
    keys.append(Key(["control", "mod1"], f"f{vt}",
                    lazy.core.change_vt(vt).when(func=lambda: qtile.core.name == "wayland")))

# Names stay 1-9 (the binds use them); labels are just the digits for now.
groups = [Group(str(i), label=str(i)) for i in range(1, 10)]
for g in groups:
    keys += [
        Key([mod], g.name, lazy.group[g.name].toscreen(), desc=f"Workspace {g.name}"),
        Key([mod, "control"], g.name, lazy.window.togroup(g.name), desc=f"Move window to {g.name}"),
        Key([mod, "shift"], g.name, lazy.window.togroup(g.name, switch_group=True),
            desc=f"Move window to {g.name} and follow"),
    ]

# Forge palette. forge-wall (matugen) writes ~/.cache/forge/qtile_colors.py from
# the wallpaper and reloads qtile; until then (or if it is broken) use the static
# Forge colours below. Both define the same keys.
FORGE_COLORS = {
    "bg": "#141210", "bg_alt": "#1d1a17", "bg_high": "#2a2622",
    "fg": "#e8dccb", "fg_dim": "#a89c8c", "outline": "#3a3530",
    "accent": "#e8742a", "ember": "#e8742a", "brass": "#c9a227", "steel": "#7a8fa6",
    "urgent": "#e0584a",
    "red": "#e0584a", "green": "#9bbf6a", "yellow": "#e8b04a",
    "blue": "#7a9ec2", "magenta": "#c27a9e", "cyan": "#6ab0a8",
}


def load_colors():
    colors = dict(FORGE_COLORS)
    path = os.path.expanduser("~/.cache/forge/qtile_colors.py")
    try:
        spec = importlib.util.spec_from_file_location("forge_qtile_colors", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        colors.update({k: v for k, v in module.colors.items() if k in colors})
    except Exception:
        pass
    return colors


colors = load_colors()


def dropdown(name, cmd):
    # --class sets the Wayland app_id, so the window is matched even if kitty forks.
    return DropDown(name, f"{terminal} --class dropdown-{name} {cmd}".strip(),
                    match=Match(wm_class=f"dropdown-{name}"),
                    width=0.6, height=0.5, x=0.2, y=0.25, opacity=0.97, on_focus_lost_hide=True)


groups.append(ScratchPad("scratch", [
    dropdown("term", ""),
    dropdown("btop", "-e btop"),
    dropdown("mixer", "-e pulsemixer"),
]))

layout_theme = dict(border_width=2, margin=8, border_focus=colors["ember"], border_normal=colors["outline"])
layouts = [
    layout.Columns(**layout_theme, border_focus_stack=colors["brass"], border_normal_stack=colors["outline"],
                   insert_position=1),
    layout.MonadTall(**layout_theme),
    layout.Max(margin=8),
]

widget_defaults = dict(font="JetBrains Mono", fontsize=13, padding=6, foreground=colors["fg"])
extension_defaults = widget_defaults.copy()


def sep():
    return widget.TextBox("·", foreground=colors["outline"], padding=4)


def bar_widgets():
    label, value = colors["fg_dim"], colors["fg"]
    tone = dict(label_color=label, value_color=value)
    return [
        widget.GroupBox(highlight_method="line", highlight_color=[colors["bg_high"], colors["bg_high"]],
                        this_current_screen_border=colors["ember"], this_screen_border=colors["steel"],
                        other_current_screen_border=colors["steel"], other_screen_border=colors["outline"],
                        active=colors["fg"], inactive=colors["fg_dim"], urgent_border=colors["urgent"],
                        urgent_text=colors["urgent"], hide_unused=False, disable_drag=True),
        widget.CurrentLayout(foreground=colors["steel"]),
        widget.Prompt(),
        widget.WindowName(max_chars=80),
        widget.Chord(),
        # Now playing from any MPRIS player (kew, Spotify, Firefox); empty when stopped.
        # Click play/pause, scroll next/previous.
        widget.Mpris2(objname=None, format="{xesam:title} · {xesam:artist}", playing_text="{track}",
                      paused_text="paused · {track}", stopped_text="", no_metadata_text="",
                      scroll=False, max_chars=48, foreground=colors["fg_dim"]),
        # Empty (zero width) unless Portage is building; carries its own separator.
        forge.Emerge(label_color=colors["brass"], value_color=value,
                     suffix=" " + forge.span("·", colors["outline"])),
        forge.Heat(**tone, hot=80, critical=95, hot_color=colors["ember"], critical_color=colors["urgent"]),
        sep(),
        forge.Gpu(**tone, on_color=colors["steel"]),
        sep(),
        widget.GenPollCommand(cmd="wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null", shell=True,
                              parse=forge.volume_parser(label, value), update_interval=2),
        sep(),
        widget.Battery(format=forge.span("bat", label) + " {percent:2.0%}{char}", charge_char="+",
                       discharge_char="", full_char="", show_short_text=False,
                       low_foreground=colors["urgent"], update_interval=30),
        sep(),
        widget.Clock(format=forge.clock_format(label)),
    ]


screens = [Screen(top=bar.Bar(bar_widgets(), 28, background=colors["bg"], margin=[6, 8, 0, 8]))]

mouse = [
    Drag([mod], "Button1", lazy.window.set_position_floating(), start=lazy.window.get_position()),
    Drag([mod], "Button3", lazy.window.set_size_floating(), start=lazy.window.get_size()),
    Click([mod], "Button2", lazy.window.bring_to_front()),
    Click([mod], "Button4", lazy.screen.prev_group()),
    Click([mod], "Button5", lazy.screen.next_group()),
]

dgroups_key_binder = None
dgroups_app_rules = []
follow_mouse_focus = True
bring_front_click = False
floats_kept_above = True
cursor_warp = False
floating_layout = layout.Floating(
    border_width=2, border_focus=colors["ember"], border_normal=colors["outline"],
    float_rules=[
        *layout.Floating.default_float_rules,
        Match(wm_class="pavucontrol"),
        Match(title="Picture-in-Picture"),
    ],
)
auto_fullscreen = True
focus_on_window_activation = "smart"
focus_previous_on_window_remove = False
reconfigure_screens = True
auto_minimize = True

wl_input_rules = {
    "type:touchpad": InputConfig(tap=True, natural_scroll=True, dwt=True),
    "type:keyboard": InputConfig(kb_layout="us", kb_repeat_rate=35, kb_repeat_delay=300),
}
wl_xcursor_theme = None
wl_xcursor_size = 24

wmname = "LG3D"


@hook.subscribe.startup_once
def autostart():
    subprocess.Popen(["sh", os.path.expanduser("~/.config/session/autostart.sh"), "qtile"])
