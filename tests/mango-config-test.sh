#!/usr/bin/env bash
# Tests for modules/mango/config.conf (run: bash tests/mango-config-test.sh)
cd "$(dirname "$0")/.." || exit 1
source tests/lib.sh
CONF=$PWD/modules/mango/config.conf
M=$(nix build --no-link --print-out-paths nixpkgs#mangowc)/bin

test_config_parses() {
  local out code=0
  out=$("$M/mango" -c "$CONF" -p 2>&1) || code=$?
  assert_eq "$code" "0"
  if grep -q ERROR <<<"$out"; then echo "$out"; return 1; fi
}

test_layouts_alternate_and_cycle() {
  cat > "$TMP/probe.sh" <<PROBE
sleep 1
tags=\$($M/mmsg get tags HEADLESS-1)
for i in 1 2 3 4; do
  echo "\$tags" | grep -o '"layout":"[^"]*"' | sed -n "\${i}p" >> $TMP/tags
done
for i in 1 2 3; do
  $M/mmsg dispatch switch_layout >/dev/null
  sleep 0.3
  $M/mmsg get monitor HEADLESS-1 | grep -o '"layout_symbol":"[^"]*"' >> $TMP/cycle
done
PROBE
  env -u WAYLAND_DISPLAY -u MANGO_INSTANCE_SIGNATURE WLR_BACKENDS=headless \
    WLR_LIBINPUT_NO_DEVICES=1 WLR_RENDERER=pixman \
    timeout 10 "$M/mango" -c "$CONF" -s "bash $TMP/probe.sh > $TMP/probe.out 2>&1" || true
  assert_eq "$(sed 's/.*:"//;s/"//' "$TMP/tags" | tr '\n' ' ')" "T DW G T "
  assert_eq "$(sed 's/.*:"//;s/"//' "$TMP/cycle" | tr '\n' ' ')" "DW G T "
}

test_overview_and_tab_bound() {
  grep -qx 'bind=SUPER,Tab,switch_layout' "$CONF"
  grep -qx 'bind=SUPER,grave,toggleoverview' "$CONF"
}

test_media_keys_work_when_locked() {
  local n bad
  n=$(grep -cE 'XF86Audio|XF86MonBrightness' "$CONF")
  [ "$n" -gt 0 ]
  bad=$(grep -E 'XF86Audio|XF86MonBrightness' "$CONF" | grep -v '^bindl=' || true)
  assert_eq "$bad" ""
}

test_palette_only() {
  [ -f "$CONF" ]
  local allowed='0x171216|0x3a2d36|0xa8c47a|0xe8a0b4|0x6b5563|0xa8939f|0x000000|0x0000009a'
  local bad
  bad=$(grep -v '^[[:space:]]*#' "$CONF" | grep -oE '0x[0-9a-fA-F]{6}' | grep -vE "^($allowed)$" || true)
  assert_eq "$bad" ""
}

# docs/MANGO-CHEATSHEET.md must list every bind in config.conf. The sheet's
# first-column `Keys` may group alternatives: `Super+H/J/K/L`, `Super+Left/Right`.
test_cheatsheet_lists_every_bind() {
  local sheet=$PWD/docs/MANGO-CHEATSHEET.md
  [ -f "$sheet" ]
  awk -F, '
    function human(k) {
      if (length(k) == 1) return toupper(k)
      if (k == "grave") return "BT"; if (k == "minus") return "-"
      if (k == "equal") return "="; if (k == "slash") return "/"
      if (k == "Page_Down") return "PageDown"; if (k == "Page_Up") return "PageUp"
      if (k == "XF86AudioRaiseVolume") return "VolumeUp"
      if (k == "XF86AudioLowerVolume") return "VolumeDown"
      if (k == "XF86AudioMute") return "Mute"
      if (k == "XF86AudioMicMute") return "MicMute"
      if (k == "XF86AudioPlay") return "Play"
      if (k == "XF86AudioStop") return "Stop"
      if (k == "XF86AudioPrev") return "Prev"
      if (k == "XF86AudioNext") return "Next"
      if (k == "XF86MonBrightnessUp") return "BrightnessUp"
      if (k == "XF86MonBrightnessDown") return "BrightnessDown"
      if (k == "btn_left") return "LeftDrag"; if (k == "btn_right") return "RightDrag"
      if (k == "DOWN") return "ScrollDown"; if (k == "UP") return "ScrollUp"
      return k
    }
    /^(bind|bindl|mousebind|axisbind)=/ {
      sub(/^[a-z]+=/, "")
      n = split($1, m, "+"); out = ""
      for (i = 1; i <= n; i++) if (m[i] != "NONE") {
        w = tolower(m[i]); out = out toupper(substr(w, 1, 1)) substr(w, 2) "+"
      }
      print out human($2)
    }' "$CONF" | sort -u > "$TMP/want"
  [ -s "$TMP/want" ]
  # Expand each backticked span of a table's first column into full combos.
  sed 's/`` *\([^`]*\)` *``/`\1BT`/g' "$sheet" | awk -F'|' '/^\| *`/ {
    s = $2
    while (match(s, /`[^`]+`/)) {
      span = substr(s, RSTART + 1, RLENGTH - 2); s = substr(s, RSTART + RLENGTH)
      if (substr(span, length(span)) == "/" && span !~ /\/.*\/$/) { print span; continue }
      n = split(span, a, "/"); p = a[1]; sub(/[^+]*$/, "", p)
      print a[1]
      for (i = 2; i <= n; i++) print (index(a[i], "+") ? a[i] : p a[i])
    }
  }' > "$TMP/have.raw"
  tr 'A-Z' 'a-z' < "$TMP/have.raw" | sort -u > "$TMP/have"
  tr 'A-Z' 'a-z' < "$TMP/want" | sort -u > "$TMP/want.l"
  local missing
  missing=$(comm -23 "$TMP/want.l" "$TMP/have")
  if [ -n "$missing" ]; then echo "not in the cheat sheet:"; echo "$missing"; return 1; fi
  # And the other way: every combo the sheet's tables list must be a real bind.
  local extra
  extra=$(comm -13 "$TMP/want.l" "$TMP/have")
  if [ -n "$extra" ]; then echo "in the cheat sheet but not bound in config.conf:"; echo "$extra"; return 1; fi
}

test_cheatsheet_bind_opens_it() {
  grep -q '^bind=SUPER+SHIFT,slash,spawn_shell,.*mango-term.*less \$HOME/.config/mango/cheatsheet.md' "$CONF"
}

# Screens-off must be a toggle: mango does not wake outputs on input, so a
# second press of the same bind is the way back.
test_screens_off_bind_toggles() {
  grep -q "^bind=SUPER+SHIFT,p,spawn_shell,wlopm --toggle '\\*'\$" "$CONF"
}

for t in test_config_parses test_layouts_alternate_and_cycle test_overview_and_tab_bound test_media_keys_work_when_locked test_palette_only test_cheatsheet_lists_every_bind test_cheatsheet_bind_opens_it test_screens_off_bind_toggles; do
  run_test $t
done
finish
