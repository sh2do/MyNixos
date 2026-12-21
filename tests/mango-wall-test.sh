#!/usr/bin/env bash
# Tests for modules/mango/mango-wall.sh (run: bash tests/mango-wall-test.sh)
cd "$(dirname "$0")/.." || exit 1
source tests/lib.sh
MANGO_WALL=$PWD/modules/mango/mango-wall.sh

# The sandbox gives RICE_* dirs; point mango-wall at its own pair inside it.
mango_dirs() {
  export MANGO_STATE_DIR="$TMP/ustate" MANGO_WALL_DIR="$TMP/uwalls"
  mkdir -p "$MANGO_WALL_DIR"
}

walls() { for w in "$@"; do : > "$MANGO_WALL_DIR/$w"; done; }

test_current_defaults_to_spring_garden() {
  mango_dirs
  walls 8g9kxk.jpg mly2vm.png
  assert_eq "$(bash "$MANGO_WALL" current)" "8g9kxk"
}

test_set_then_current() {
  mango_dirs
  walls 8g9kxk.jpg mly2vm.png
  bash "$MANGO_WALL" set mly2vm
  assert_eq "$(bash "$MANGO_WALL" current)" "mly2vm"
}

test_set_rejects_unknown() {
  mango_dirs
  walls 8g9kxk.jpg mly2vm.png
  bash "$MANGO_WALL" set mly2vm
  local err code=0
  err=$(bash "$MANGO_WALL" set nope 2>&1 >/dev/null) || code=$?
  [ "$code" -ne 0 ]
  assert_contains "$err" "no such wallpaper"
  assert_eq "$(cat "$MANGO_STATE_DIR/current")" "mly2vm"
}

test_current_falls_back_on_unknown_id() {
  mango_dirs
  walls 8g9kxk.jpg mly2vm.png
  mkdir -p "$MANGO_STATE_DIR"
  echo gone > "$MANGO_STATE_DIR/current"
  assert_eq "$(bash "$MANGO_WALL" current)" "8g9kxk"
}

test_list_prints_all_ids() {
  mango_dirs
  walls 8g9kxk.jpg jeyo1m.jpg mly2vm.png neko5k.jpg 2e2xyx.jpg 427owm.jpg rdrqz7.jpg vqv3p8.jpg
  assert_eq "$(bash "$MANGO_WALL" list)" "$(printf '%s\n' 2e2xyx 427owm 8g9kxk jeyo1m mly2vm neko5k rdrqz7 vqv3p8)"
}

test_unknown_command_fails() {
  mango_dirs
  local code=0
  bash "$MANGO_WALL" frobnicate >/dev/null 2>&1 || code=$?
  [ "$code" -ne 0 ]
}

for t in test_current_defaults_to_spring_garden test_set_then_current test_set_rejects_unknown \
  test_current_falls_back_on_unknown_id test_list_prints_all_ids test_unknown_command_fails; do
  run_test "$t"
done
finish
