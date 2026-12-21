# mango cheat sheet

Open this any time with `Super+Shift+/`. Scroll with the arrows, `q` closes it.
Super is the Windows key. The binds live in `modules/mango/config.conf`.

## Keybinds

### Apps and launcher

| Keys | Does |
| --- | --- |
| `Super+Space` | Vicinae: apps, clipboard, emoji, calculator |
| `Super+T` | Terminal (kitty, floating) |
| `Super+D` | Firefox |
| `Super+E` | Files (Nautilus) |
| `Super+S` | Steam |
| `Super+Z` | Discord |
| `Super+X` | Kate |
| `Super+A` | Antigravity |
| `Super+Alt+V` | Clipboard history menu |
| `Super+Ctrl+W` | Wallpaper picker |
| `Super+Alt+F` | Focus mode on / off |
| `Super+Shift+/` | This cheat sheet |
| `Super+Alt+S` | Screen reader (Orca) on / off |

### Windows

| Keys | Does |
| --- | --- |
| `Super+Q` | Close the window |
| `Super+H/J/K/L` | Focus left / down / up / right |
| `Super+Left/Down/Up/Right` | Focus left / down / up / right |
| `Super+Ctrl+H/J/K/L` | Swap the window with its neighbour |
| `Super+Ctrl+Left/Down/Up/Right` | Swap the window with its neighbour |
| `Super+F` | Maximise to the screen (gaps kept) |
| `Super+Shift+F` | Fullscreen |
| `Super+V` | Float / tile the window |
| `Super+C` | Centre the window |
| `Super+-` | Narrower by 50 px |
| `Super+=` | Wider by 50 px |
| `Super+Shift+-` | Shorter by 50 px |
| `Super+Shift+=` | Taller by 50 px |
| `Super+LeftDrag` | Move a window with the mouse |
| `Super+RightDrag` | Resize a window with the mouse |

### Monitors

| Keys | Does |
| --- | --- |
| `Super+Shift+H/J/K/L` | Focus the monitor left / down / up / right |
| `Super+Shift+Left/Down/Up/Right` | Focus the monitor left / down / up / right |
| `Super+Shift+Ctrl+H/J/K/L` | Send the window to the monitor left / down / up / right |
| `Super+Shift+Ctrl+Left/Down/Up/Right` | Send the window to the monitor left / down / up / right |

### Layouts and overview

| Keys | Does |
| --- | --- |
| `Super+Tab` | Cycle this tag's layout: tile, dwindle, grid |
| ``Super+` `` | Overview of every tag |
| `Super+O` | Overview (same thing) |

### Tags (workspaces)

| Keys | Does |
| --- | --- |
| `Super+1/2/3/4/5/6/7/8/9` | Go to tag 1 to 9 |
| `Super+Ctrl+1/2/3/4/5/6/7/8/9` | Send the window to tag 1 to 9 |
| `Super+PageDown/PageUp` | Next / previous tag |
| `Super+U/I` | Next / previous tag |
| `Super+Ctrl+PageDown/PageUp` | Send the window to the next / previous tag |
| `Super+Ctrl+U/I` | Send the window to the next / previous tag |
| `Super+ScrollDown/ScrollUp` | Next / previous tag that has windows |

### Media and brightness

These work on the lock screen too.

| Keys | Does |
| --- | --- |
| `VolumeUp/VolumeDown` | Volume up / down 10% (the pod shows it) |
| `Mute` | Mute / unmute the speakers |
| `MicMute` | Mute / unmute the microphone |
| `Play` | Play / pause |
| `Stop` | Stop |
| `Prev/Next` | Previous / next track |
| `BrightnessUp/BrightnessDown` | Brightness up / down 10% |

### Screenshots

Saved to `~/Pictures/Screenshots` and copied to the clipboard.

| Keys | Does |
| --- | --- |
| `Print` | Screenshot of a region you drag |
| `Ctrl+Print` | Screenshot of the whole screen |

### System and power

| Keys | Does |
| --- | --- |
| `Super+Alt+L` | Lock the screen |
| `Super+Shift+Q` | Power menu |
| `Super+Shift+E` | Power menu |
| `Ctrl+Alt+Delete` | Power menu |
| `Super+Shift+P` | Screens off — press again to wake |
| `Super+Shift+R` | Reload the mango config |

## What you can do on mango

**Tiling, three ways.** Every tag has a layout: tile (one big window, the rest
stacked beside it), dwindle (each new window halves the last one's space) or
grid (everything the same size). Tags start alternating, so 1 is tile, 2
dwindle, 3 grid, 4 tile again and so on up to 9. `Super+Tab` cycles the current
tag through the three. You can also click the layout glyph in the left pod.

**Overview.** ``Super+` `` (or `Super+O`) pulls back to show every tag at
once, so you can see where things are. Pick a window to jump to it.

**The frosted look.** Windows are slightly see-through (a touch more when they
are not focused), blurred behind, with rounded corners, soft shadows and a lichen
border on the focused one. The colours are plum, rose and lichen green.

**The three pods** float at the top edge and hide under a fullscreen window.

- Left: a dot for each tag that is showing or has windows. Lichen is the tag you
  are on, rose dots have windows. Click a dot to jump there. The glyph beside
  them is the tag's layout; click it to cycle.
- Centre: the day and clock, and the song's title in rose while music plays.
  Tap it to play or pause. It grows for a new track, for notifications (tap a
  card to open it, right-click to dismiss it without opening) and for the volume and brightness bars, then settles back.
  While something is fullscreen, or in focus mode or a game, ordinary notices
  are held quietly and summed up in one notice afterwards. Critical ones still
  show, and stay until you click them; right-click to just dismiss one.
- Right: focus mode and game chips (only while on), the weather, your phone
  (battery; click rings it, right-click sends a file), the fan boost (only while
  on), the power profile (click to change), the battery, and ⏻ for the power
  menu.

**Vicinae** (`Super+Space`) is the launcher: apps, clipboard history, emoji, a
calculator and more, in the same plum colours.

**Wallpapers.** `Super+Ctrl+W` opens the picker with the six hand-picked walls.
Arrows or hjkl to move, Enter to pick, Esc to close. The wall you pick is
remembered. In a terminal, `mango-wall list` shows the ids and `mango-wall set ID`
switches.

**Focus mode** (`Super+Alt+F`, or click its chip in the right pod) holds
notifications until you end it, then gives you a one-line summary. Critical ones
still come through.

**Phone link.** With the phone paired through KDE Connect, its notifications show
in the centre pod, and its battery sits in the right pod.

**Lock and sleep.** The screen locks after 5 minutes idle (or `Super+Alt+L`) and
the screens turn off after 10. A key press or mouse move brings them back.
