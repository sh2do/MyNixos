#!/usr/bin/env bash
# Safety lint for docs/GENTOO-INSTALL.md, the Gentoo install guide the user
# types by hand (run: bash tests/gentoo-guide-test.sh). It reads the guide's
# ```sh blocks; prose may mention anything.
cd "$(dirname "$0")/.." || exit 1
source tests/lib.sh
GUIDE=${GUIDE:-$PWD/docs/GENTOO-INSTALL.md}
LABEL='^\*\*Runs in: (NixOS host \((root|you)\)|rescue \(RAM\)|chroot|Gentoo \((root|you)\))\*\*$'
DESTRUCTIVE='(^|[[:space:];|&])(resize2fs|parted|mkfs(\.[a-z0-9]+)?|wipefs|sgdisk)( |$)'

# commands — every line inside a ```sh block, as "<chapter>\t<line>"
commands() {
  awk '/^## [0-9]+\./ { ch = $2 + 0 }
       /^```sh/ { inblock = 1; next }
       /^```/ { inblock = 0; next }
       inblock && $0 !~ /^[[:space:]]*(#|$)/ { print ch "\t" $0 }' "$GUIDE"
}

# blocks — each ```sh block joined onto one line, after its label: "<label>\t<cmds>"
blocks() {
  awk '/^```sh/ { inblock = 1; body = ""; next }
       /^```/ && inblock { inblock = 0; print label "\t" body; next }
       inblock { body = body " ; " $0; next }
       NF { label = $0 }' "$GUIDE"
}

test_every_command_block_is_labelled() {
  [ -f "$GUIDE" ]
  local bad
  # The regex goes through ENVIRON: awk -v would eat its backslashes.
  bad=$(LABEL="$LABEL" awk '/^```sh/ { if (last !~ ENVIRON["LABEL"]) print NR": "last } NF { last = $0 }' "$GUIDE")
  if [ -n "$bad" ]; then echo "    unlabelled blocks (line: text before):"; echo "$bad" | sed 's/^/      /'; return 1; fi
}

test_destructive_commands_only_touch_p2_or_p3() {
  [ -f "$GUIDE" ]
  local line bad=0
  while IFS=$'\t' read -r _ line; do
    grep -qE "$DESTRUCTIVE" <<<"$line" || continue
    if grep -q 'nvme0n1p1' <<<"$line" || ! grep -qE '/dev/nvme0n1(p2|p3)?( |$)' <<<"$line"; then
      echo "    wrong target: $line"; bad=1
    fi
    if grep -qE '(^|[ ;|&])mkfs' <<<"$line" && ! grep -q 'nvme0n1p3' <<<"$line"; then
      echo "    mkfs off p3: $line"; bad=1
    fi
  done < <(commands)
  [ "$bad" -eq 0 ]
}

test_shrink_order_is_safe() {
  [ -f "$GUIDE" ]
  local ch2 shrink part grow
  ch2=$(commands | awk -F'\t' '$1 == 2 { print NR "\t" $2 }')
  shrink=$(grep -m1 -E 'resize2fs /dev/nvme0n1p2 [0-9]+G( |$)' <<<"$ch2")
  part=$(grep -m1 -E 'resizepart 2 [0-9]+GiB' <<<"$ch2")
  grow=$(grep -E 'resize2fs /dev/nvme0n1p2$' <<<"$ch2" | tail -1)
  [ -n "$shrink" ] && [ -n "$part" ] && [ -n "$grow" ] || { echo "    missing shrink / resizepart / grow in chapter 2"; return 1; }
  [ "${shrink%%$'\t'*}" -lt "${part%%$'\t'*}" ] && [ "${part%%$'\t'*}" -lt "${grow%%$'\t'*}" ] \
    || { echo "    order must be: resize2fs <size>, resizepart, resize2fs"; return 1; }
  local fs end
  fs=$(grep -oE 'p2 [0-9]+G' <<<"$shrink" | grep -oE '[0-9]+G' | tr -d G)
  end=$(grep -oE 'resizepart 2 [0-9]+' <<<"$part" | grep -oE '[0-9]+$')
  [ "$fs" -lt "$end" ] || { echo "    filesystem ${fs}G must be smaller than the partition end ${end}GiB"; return 1; }
}

test_guide_never_installs_bootloader() {
  [ -f "$GUIDE" ]
  if commands | grep -E 'bootctl +(install|update)|grub-install'; then return 1; fi
}

test_destructive_steps_show_lsblk_first() {
  [ -f "$GUIDE" ]
  local ch2 first_lsblk first_destructive
  ch2=$(commands | awk -F'\t' '$1 == 2 { print NR "\t" $2 }')
  first_lsblk=$(grep -m1 -E $'\tlsblk' <<<"$ch2" | cut -f1)
  first_destructive=$(grep -m1 -E "$DESTRUCTIVE" <<<"$ch2" | cut -f1)
  [ -n "$first_lsblk" ] && [ -n "$first_destructive" ] && [ "$first_lsblk" -lt "$first_destructive" ] \
    || { echo "    chapter 2 must run lsblk before its first destructive command"; return 1; }
}

test_every_step_has_a_check() {
  [ -f "$GUIDE" ]
  local bad
  bad=$(awk '/^##+ / { if (step != "" && !seen) print step; step = ""; seen = 0 }
             /^### / { step = NR": "$0 }
             /^You should see:/ { seen = 1 }
             END { if (step != "" && !seen) print step }' "$GUIDE")
  if [ -n "$bad" ]; then echo "    steps without 'You should see:':"; echo "$bad" | sed 's/^/      /'; return 1; fi
}

test_guide_checks_esp_space_before_kernel() {
  [ -f "$GUIDE" ]
  local df kernel
  df=$(commands | grep -n -m1 -E $'\tdf -h /efi' | cut -d: -f1)
  kernel=$(commands | grep -n -m1 -E 'emerge .*gentoo-kernel-bin' | cut -d: -f1)
  [ -n "$df" ] && [ -n "$kernel" ] && [ "$df" -lt "$kernel" ] \
    || { echo "    'df -h /efi' must come before the first gentoo-kernel-bin emerge"; return 1; }
}

test_chroot_only_commands_are_in_chroot() {
  [ -f "$GUIDE" ]
  local bad
  # rc-update --user (per-user services) is meant to run as you.
  bad=$(blocks | sed 's/rc-update --user//g' | grep -E $'\t.*(^|[[:space:];|&])(emerge|emerge-webrsync|passwd|useradd|rc-update|eselect)( |$)' \
    | grep -vE '^\*\*Runs in: (chroot|Gentoo \(root\))\*\*'$'\t' || true)
  if [ -n "$bad" ]; then echo "    Gentoo-only commands outside chroot/Gentoo (root):"; echo "$bad" | cut -c1-160 | sed 's/^/      /'; return 1; fi
}

test_rescue_is_removed_at_the_end() {
  [ -f "$GUIDE" ]
  local ch
  ch=$(awk '/^## [0-9]+\./ { ch = $2 + 0 } /rice\.rescue\.enable = false;/ { print ch; exit }' "$GUIDE")
  [ -n "$ch" ] && [ "$ch" -gt 5 ] || { echo "    'rice.rescue.enable = false;' must come after the first-boot chapter (5)"; return 1; }
}

# Current drivers always build the open module (USE=kernel-open is gone);
# what matters is that the module follows gentoo-kernel-bin upgrades.
test_nvidia_follows_the_dist_kernel() {
  [ -f "$GUIDE" ]
  commands | grep -qE 'x11-drivers/nvidia-drivers[^/]* dist-kernel' \
    || { echo "    no 'x11-drivers/nvidia-drivers dist-kernel' in package.use"; return 1; }
}

test_entry_survives_switch_is_checked() {
  [ -f "$GUIDE" ]
  local ch5 switch check
  ch5=$(commands | awk -F'\t' '$1 == 5 { print NR "\t" $2 }')
  switch=$(grep -m1 -E $'\tnh os switch' <<<"$ch5" | cut -f1)
  check=$(grep -E 'loader/entries|bootctl list' <<<"$ch5" | grep gentoo | tail -1 | cut -f1)
  [ -n "$switch" ] && [ -n "$check" ] && [ "$switch" -lt "$check" ] \
    || { echo "    chapter 5 must run nh os switch, then check the gentoo entry is still there"; return 1; }
}

# before PATTERN_A PATTERN_B — the first command matching A comes before the first matching B
before() {
  local a b
  a=$(commands | grep -n -m1 -E "$1" | cut -d: -f1)
  b=$(commands | grep -n -m1 -E "$2" | cut -d: -f1)
  [ -n "$a" ] && [ -n "$b" ] && [ "$a" -lt "$b" ] || { echo "    '$1' must come before '$2'"; return 1; }
}

test_entry_token_and_machine_id_set_before_kernel() {
  [ -f "$GUIDE" ]
  before 'echo gentoo > /etc/kernel/entry-token' 'emerge .*gentoo-kernel-bin'
  before 'machine-id' 'emerge .*gentoo-kernel-bin'
}

test_installkernel_rebuilt_with_new_flags() {
  [ -f "$GUIDE" ]
  before 'emerge .*--changed-use .*sys-kernel/installkernel' 'emerge .*gentoo-kernel-bin'
}

test_old_bin_kernels_get_cleaned() {
  [ -f "$GUIDE" ]
  commands | awk -F'\t' '$1 >= 5' | grep -q 'emerge --ask --depclean' \
    || { echo "    no depclean step for old gentoo-kernel-bin versions after first boot"; return 1; }
}

test_localmodconfig_starts_from_a_config() {
  [ -f "$GUIDE" ]
  before 'cp .*/\.config \.config' 'make localmodconfig'
}

test_no_commands_that_fail_harmlessly() {
  [ -f "$GUIDE" ]
  if grep -E 'setfont ter-' "$GUIDE"; then echo "    the rescue image has no Terminus fonts"; return 1; fi
  if grep -F 'will reinstall its own' "$GUIDE"; then echo "    NixOS keeps a newer loader binary; don't promise a reinstall"; return 1; fi
  if commands | grep -E 'eselect kernel set [0-9]'; then echo "    a bare number can pick the -gentoo-dist tree"; return 1; fi
}

test_you_blocks_stay_unprivileged() {
  [ -f "$GUIDE" ]
  local bad
  bad=$(blocks | grep -E '^\*\*Runs in: [^*]*\(you\)\*\*'$'\t' | grep -E 'sudo -i ; [^ ]' || true)
  if [ -n "$bad" ]; then echo "    commands after 'sudo -i' in a (you) block:"; echo "$bad" | cut -c1-160 | sed 's/^/      /'; return 1; fi
}

test_chroot_entry_sets_a_known_term() {
  [ -f "$GUIDE" ]
  [ "$(commands | grep -c 'export TERM=xterm-256color')" -ge 2 ] \
    || { echo "    both chroot entries (3.8, 3.9) need export TERM=xterm-256color"; return 1; }
}

test_lost_stage3_variable_can_be_recovered() {
  [ -f "$GUIDE" ]
  grep -qF 'S=$(ls stage3-*.tar.xz)' "$GUIDE" || { echo "    no way to set \$S again after a lost shell"; return 1; }
}

for t in test_every_command_block_is_labelled test_destructive_commands_only_touch_p2_or_p3 \
  test_shrink_order_is_safe test_guide_never_installs_bootloader test_destructive_steps_show_lsblk_first \
  test_every_step_has_a_check test_guide_checks_esp_space_before_kernel test_chroot_only_commands_are_in_chroot \
  test_rescue_is_removed_at_the_end test_nvidia_follows_the_dist_kernel test_entry_survives_switch_is_checked \
  test_entry_token_and_machine_id_set_before_kernel test_installkernel_rebuilt_with_new_flags test_old_bin_kernels_get_cleaned \
  test_localmodconfig_starts_from_a_config test_no_commands_that_fail_harmlessly test_you_blocks_stay_unprivileged \
  test_chroot_entry_sets_a_known_term test_lost_stage3_variable_can_be_recovered; do
  run_test "$t"
done
finish
