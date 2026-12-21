#!/usr/bin/env bash
# Tests for modules/lock/rice-dpms.sh (run: bash tests/rice-dpms-test.sh)
cd "$(dirname "$0")/.." || exit 1
source tests/lib.sh
RICE_DPMS=$PWD/modules/lock/rice-dpms.sh

test_dpms_off_mango() {
  stub wlopm; stub niri
  env -u NIRI_SOCKET MANGO_INSTANCE_SIGNATURE=/x bash "$RICE_DPMS" off
  assert_eq "$(cat "$TMP/calls")" "wlopm --off *"
}

test_dpms_on_mango() {
  stub wlopm; stub niri
  env -u NIRI_SOCKET MANGO_INSTANCE_SIGNATURE=/x bash "$RICE_DPMS" on
  assert_eq "$(cat "$TMP/calls")" "wlopm --on *"
}

test_dpms_uses_niri_otherwise() {
  stub wlopm; stub niri
  env -u MANGO_INSTANCE_SIGNATURE bash "$RICE_DPMS" off
  assert_eq "$(cat "$TMP/calls")" "niri msg action power-off-monitors"
}

test_dpms_on_is_a_no_op_on_niri() {
  stub wlopm; stub niri
  env -u MANGO_INSTANCE_SIGNATURE bash "$RICE_DPMS" on
  assert_eq "$(cat "$TMP/calls")" ""
}

test_dpms_stale_mango_signature_in_niri_is_niri() {
  stub wlopm; stub niri
  NIRI_SOCKET=/s MANGO_INSTANCE_SIGNATURE=/x bash "$RICE_DPMS" off
  assert_eq "$(cat "$TMP/calls")" "niri msg action power-off-monitors"
}

test_dpms_rejects_unknown_arg() {
  stub wlopm; stub niri
  local code=0
  bash "$RICE_DPMS" sideways 2>/dev/null || code=$?
  [ "$code" -ne 0 ]
  assert_eq "$(cat "$TMP/calls")" ""
}

for t in test_dpms_stale_mango_signature_in_niri_is_niri test_dpms_off_mango test_dpms_on_mango test_dpms_uses_niri_otherwise test_dpms_on_is_a_no_op_on_niri \
  test_dpms_rejects_unknown_arg; do
  run_test "$t"
done
finish
