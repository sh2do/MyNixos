# mango: after the switch

Run `nh os switch`, log out, then tick these off. `Super+Shift+/` opens the [cheat sheet](MANGO-CHEATSHEET.md).

- [ ] **Login:** pick "mango" under the password field in SDDM (Left/Right or a click) and log in.
- [ ] **Layouts per tag:** tag 1 is tile, 2 dwindle, 3 grid, then it repeats. Open a few windows on each. `Super+Tab` cycles the current tag's layout; clicking the glyph in the left pod does the same.
- [ ] **Overview:** `` Super+` `` (and `Super+O`) shows every tag; pick a window to leave it.
- [ ] **Blur and opacity:** windows are frosted, a little clearer when not focused; the focused one has a lichen border. Check it doesn't stutter while dragging a window with `Super+LeftDrag`.
- [ ] **Pods:** left shows the tag dots (lichen is current, rose has windows; click one to jump). Centre shows the clock and the song while music plays; tap it to play/pause. Right shows weather, phone, power profile, battery and ⏻.
- [ ] **Centre-pod notices:** `notify-send hi` grows the pod into a card; the volume and brightness keys show their bars; a notice sent while a window is fullscreen is held and summed up after you leave it.
- [ ] **Vicinae:** `Super+Space` opens it in plum; try apps, clipboard, emoji, the calculator.
- [ ] **Wallpaper picker:** `Super+Ctrl+W` shows the six walls; arrows and Enter pick one, Esc closes. The pick survives a re-login.
- [ ] **Lock and screen off:** `Super+Alt+L` locks. Idle for 5 minutes: it locks. At 10 minutes the screens turn off; a key press brings them back.
- [ ] **Screenshots:** `Print` (region) and `Ctrl+Print` (whole screen) save to `~/Pictures/Screenshots` and fill the clipboard. Screen-share from Firefox or Discord through the portal (a window and the whole screen both work).
- [ ] **Cheat sheet:** `Super+Shift+/` opens it in a floating terminal; `q` closes it.
- [ ] **niri still fine:** log out, pick niri. `RICE_MASCOT=raven` still gives the raven, the boot splash is unchanged.

Optional cleanup of the old Umbriel session's leftovers:

```sh
rm -r ~/.local/state/umbriel ~/.local/share/wallpapers/umbriel ~/.config/umbriel*
```
