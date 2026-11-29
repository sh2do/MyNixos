#!/usr/bin/env bash
# The rescue entry's kernel + initrd must leave room on the 1G ESP for NixOS
# generations and two Gentoo kernels (run: bash tests/rescue-size-test.sh).
# Slow: builds the rescue image.
cd "$(dirname "$0")/.." || exit 1
source tests/lib.sh
FLAKE=$PWD
LIMIT=$((450 * 1024 * 1024))

test_rescue_files_fit_the_esp() {
  local attr='nixosConfigurations.nixos.config.boot.loader.systemd-boot.extraFiles'
  local total=0 f p drv
  for f in rescue/bzImage rescue/initrd; do
    # The value is a file inside a store path: build the derivation behind it.
    p=$(nix eval --raw "$FLAKE#$attr.\"$f\"")
    for drv in $(nix eval --raw "$FLAKE#$attr.\"$f\"" --apply 'p: builtins.concatStringsSep " " (builtins.attrNames (builtins.getContext p))'); do
      nix build --no-link "$drv^*"
    done
    total=$((total + $(du -bL "$p" | cut -f1)))
  done
  echo "    rescue files: $((total / 1024 / 1024)) MiB (limit $((LIMIT / 1024 / 1024)) MiB)"
  [ "$total" -le "$LIMIT" ]
}

run_test test_rescue_files_fit_the_esp
finish
