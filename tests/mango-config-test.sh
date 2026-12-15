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

for t in test_config_parses test_layouts_alternate_and_cycle test_overview_and_tab_bound test_media_keys_work_when_locked test_palette_only; do
  run_test $t
done
finish
