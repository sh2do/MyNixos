# Gentoo Dual-Boot Install Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the user a one-off "NixOS rescue (RAM)" boot entry for shrinking the NixOS root, plus a typed-by-hand guide that takes them from a shrunk disk to a booting OpenRC Gentoo with qtile and mangowm.

**Architecture:** A NixOS module builds the netboot-minimal live system from the flake's own `nixpkgs` and puts its kernel and initrd on the ESP as an extra systemd-boot entry, toggled by `rice.rescue.enable`. Everything Gentoo-side is a Markdown guide the user follows in a separate terminal. A shell lint test guards the guide's safety rules.

**Tech Stack:** NixOS modules (systemd-boot `extraFiles`/`extraEntries`, `installer/netboot/netboot-minimal.nix`), bash tests on `tests/lib.sh`, Gentoo (OpenRC desktop profile, Portage, GURU overlay, installkernel + dracut, btrfs).

**Spec:** `docs/superpowers/specs/2026-11-28-gentoo-dualboot-install-design.md`

## Global Constraints

- Claude never runs `sudo`, never switches, and never touches the disk. Every root command is in the guide for the user to type.
- NixOS must not be harmed. The worst case is "wipe the Gentoo partition and its boot entry".
- Gentoo never runs `bootctl install` or `bootctl update`. NixOS owns the loader.
- Disk: `nvme0n1p1` ESP (1G, NixOS `/boot`, Gentoo `/efi`); `nvme0n1p2` NixOS ext4; new `nvme0n1p3` Gentoo btrfs, label `gentoo`. Split ≈ 500G NixOS / ≈ 450G Gentoo.
- Gentoo: OpenRC, profile `default/linux/amd64/23.0/desktop`, stage3 `stage3-amd64-desktop-openrc`.
- Kernel: `sys-kernel/gentoo-kernel-bin` first; a custom kernel is a later chapter, with the bin kernel kept as fallback. At most two Gentoo kernels on the ESP.
- NVIDIA: `x11-drivers/nvidia-drivers` with `USE=kernel-open` (RTX 5070 Laptop, Blackwell). Compositors run on the Intel iGPU. No NVIDIA modules in the initramfs.
- Session: `elogind`, PipeWire + WirePlumber via `gentoo-pipewire-launcher`, NetworkManager.
- qtile: `x11-wm/qtile` with `USE=wayland`. mangowm: GURU overlay, one ebuild pinned after checking which is current (`gui-wm/mangowm` is the expected one), plus `gui-libs/scenefx` and wlroots 0.19 on `~amd64`.
- `~amd64` only where needed. Compile by default; `-bin` only for a short list of giants (`www-client/firefox-bin`, `dev-lang/rust-bin`).
- No encryption. Separate `/home`, users and machine-id. The NixOS partition is never mounted read-write from Gentoo.
- Hardware clock UTC; timezone `Africa/Nairobi` (the guide asks the user to confirm).
- The install ends with login, Wi-Fi, audio, and both compositors launchable from a TTY with stock configs. No rice.
- Backup is a check, not a gate: `/etc/nixos` committed and pushed, plus a one-line warning that a copy on the same disk doesn't count.
- Every guide step gives the command(s), a plain explanation of what and why, and a "you should see" check.

## Review Focus

1. **The wrong device gets typed into a destructive command.** Every `resize2fs`, `parted`, `mkfs`, `wipefs` step must first show `lsblk -f` output with the expected values to match, and must target `p2`/`p3` only. *Test:* `test_destructive_commands_only_touch_p2_or_p3` (Task 2).
2. **A command runs in the wrong place.** For example, `passwd` on the NixOS host instead of in the chroot changes NixOS's root password. Every code block must sit under a "Runs in:" label. *Test:* `test_every_command_block_is_labelled` (Task 2).
3. **The shrink order is backwards.** ext4 must be shrunk below the partition end before the partition shrinks, then grown to fill. *Test:* `test_shrink_order_is_safe` (Task 2).
4. **The ESP runs out of space** with the rescue image, two Gentoo kernels and NixOS generations all on it. The rescue files must be ≤ 450 MiB, and the guide checks `df -h /efi` before installing a kernel. *Tests:* `tests/rescue-size-test.sh` (Task 1) and `test_guide_checks_esp_space_before_kernel` (Task 3).
5. **Gentoo takes over or loses the boot menu.** No `bootctl install`. The Gentoo entry must survive `nh os switch`; this holds because the NixOS builder only prunes `nixos*` entries (`systemd-boot-builder.py:459`, `:634`). *Test:* `test_guide_never_installs_bootloader` (Task 2). The guide's first-boot chapter has the user run a switch and confirm the entry is still there (Task 4).

---

## File Structure

- `modules/boot/rescue.nix` (create): the rescue entry and the `rice.rescue.enable` option.
- `modules/boot/default.nix` (modify): imports `./rescue.nix`.
- `tests/config-test.sh` (modify): eval checks for the entry.
- `tests/rescue-size-test.sh` (create): builds the rescue files and measures them.
- `docs/GENTOO-INSTALL.md` (create): the guide.
- `tests/gentoo-guide-test.sh` (create): lint for the guide's safety rules.
- `README.md` (modify): one line linking the guide.

### Task 1: The rescue boot entry

**Files:**
- Create: `modules/boot/rescue.nix`
- Modify: `modules/boot/default.nix` (add `imports = [ ./rescue.nix ];`)
- Modify: `tests/config-test.sh`
- Create: `tests/rescue-size-test.sh`

**Interfaces:**
- Produces: option `rice.rescue.enable` (bool, default `true`). The ESP files `rescue/bzImage` and `rescue/initrd`, and the entry `rescue.conf` with title `NixOS rescue (RAM)` and `sort-key z-rescue`, so it lists last and is never the default. Task 4's last chapter tells the user to set `rice.rescue.enable = false;`.

- [ ] **Step 1: Write the failing eval test** in `tests/config-test.sh`:

```bash
test_rescue_entry_is_declared() {
  assert_eq "$(sys_eval boot.loader.systemd-boot.extraFiles --apply 'f: builtins.sort builtins.lessThan (builtins.attrNames f)')" '["rescue/bzImage","rescue/initrd"]'
  local e; e=$(sys_eval 'boot.loader.systemd-boot.extraEntries."rescue.conf"')
  assert_contains "$e" "title NixOS rescue (RAM)"
  assert_contains "$e" "linux /rescue/bzImage"
  assert_contains "$e" "initrd /rescue/initrd"
  assert_contains "$e" "init=/nix/store/"
  assert_contains "$e" "sort-key z-rescue"
}
```

If the image's `extraFiles` keys collide with anything already present, assert that the rescue keys are a subset instead of exact equality.

- [ ] **Step 2: Run it to see it fail**

Run: `bash tests/config-test.sh 2>&1 | grep -A3 rescue`
Expected: FAIL (the attribute is missing).

- [ ] **Step 3: Implement `modules/boot/rescue.nix`** taking `{ config, lib, pkgs, inputs, ... }`.
  - Evaluate a second system with `inputs.nixpkgs.lib.nixosSystem { system = "x86_64-linux"; modules = [ "${inputs.nixpkgs}/nixos/modules/installer/netboot/netboot-minimal.nix" { environment.systemPackages = with pkgs; [ parted e2fsprogs btrfs-progs gptfdisk ]; } ]; }`. Take its `config.system.build` and `config.boot.kernelParams`.
  - Under `lib.mkIf config.rice.rescue.enable`: `extraFiles."rescue/bzImage" = "${build.kernel}/bzImage"`, `extraFiles."rescue/initrd" = "${build.netbootRamdisk}/initrd"`, and `extraEntries."rescue.conf"` with `title`, `sort-key`, `linux`, `initrd`, and `options init=${build.toplevel}/init ${toString kernelParams}`. This mirrors `netbootIpxeScript` in `nixos/modules/installer/netboot/netboot.nix:114`.
  - Header comment in the style of `modules/boot/default.nix`: what it's for (the offline ext4 shrink, see `docs/GENTOO-INSTALL.md`) and how to turn it off.

- [ ] **Step 4: Run the eval test**

Run: `bash tests/config-test.sh`
Expected: all tests PASS, including `test_rescue_entry_is_declared`.

- [ ] **Step 5: Write `tests/rescue-size-test.sh`.** It builds both `extraFiles` paths with `nix build --no-link --print-out-paths` on `.#nixosConfigurations.nixos.config.boot.loader.systemd-boot.extraFiles."rescue/…"`. It sums their sizes with `du -bL` and fails if the total is over 450 MiB (471859200 bytes). It prints the total in MiB either way.

- [ ] **Step 6: Run it**

Run: `bash tests/rescue-size-test.sh`
Expected: PASS with a total under 450 MiB. If it's over, trim the rescue system (for example `documentation.enable = false;`, no firmware beyond what the NVMe needs) until it passes. Report the real number to the user.

- [ ] **Step 7: Confirm the whole system still builds**

Run: `nix build --no-link .#nixosConfigurations.nixos.config.system.build.toplevel`
Expected: success. Don't switch; that's the user's job.

- [ ] **Step 8: Commit**

```bash
git add modules/boot/rescue.nix modules/boot/default.nix tests/config-test.sh tests/rescue-size-test.sh
git commit -m "boot: a RAM-only NixOS rescue entry for the offline ext4 shrink"
```

### Task 2: Guide chapters 1–3 (backup check, shrink, stage3 + chroot) and the guide lint

**Files:**
- Create: `docs/GENTOO-INSTALL.md`
- Create: `tests/gentoo-guide-test.sh`
- Modify: `README.md` (one line under its docs links)

**Interfaces:**
- Produces, for Tasks 3–4:
  - Chapter headings `## N. Title`.
  - A label line directly before every fenced `sh` block, exactly one of `**Runs in: NixOS host (root)**`, `**Runs in: NixOS host (you)**`, `**Runs in: rescue (RAM)**`, `**Runs in: chroot**`, `**Runs in: Gentoo (root)**`, `**Runs in: Gentoo (you)**`.
  - A check after each step, starting `You should see:`.
  - Mount point `/mnt/gentoo`. Btrfs subvolumes `@` (root), `@home`, `@var_tmp` (Portage builds, outside snapshots), `@snapshots` (empty, for project 3).

- [ ] **Step 1: Write `tests/gentoo-guide-test.sh`** in the style of `tests/rice-backup-test.sh` (sourcing `tests/lib.sh`), with these tests:
  - `test_every_command_block_is_labelled`: every line opening a ```` ```sh ```` block is preceded (blank lines skipped) by a `**Runs in: …**` label from the list above.
  - `test_destructive_commands_only_touch_p2_or_p3`: every `resize2fs|parted|mkfs|wipefs|sgdisk` line names `/dev/nvme0n1p2`, `/dev/nvme0n1p3` or `/dev/nvme0n1` (whole-disk parted), and never `nvme0n1p1`. `mkfs` targets `nvme0n1p3` only.
  - `test_shrink_order_is_safe`: in chapter 2, the first `resize2fs` (with a size) comes before `parted … resizepart`, which comes before a second `resize2fs` with no size. The first size (G) is smaller than the `resizepart` end (GiB).
  - `test_guide_never_installs_bootloader`: no `bootctl install`, `bootctl update` or `grub-install` anywhere.
  - `test_destructive_steps_show_lsblk_first`: each chapter-2 destructive command has an `lsblk` command earlier in the same chapter.
  - `test_every_step_has_a_check`: every `### ` step heading is followed by a `You should see:` before the next `### `.

- [ ] **Step 2: Run it to see it fail**

Run: `bash tests/gentoo-guide-test.sh`
Expected: FAIL (the guide doesn't exist).

- [ ] **Step 3: Write the guide's intro and chapters 1–3.**
  - **Intro:** what's about to happen. The three places commands run. How to read chapter 2 without a browser: the GitHub copy on the phone, or writing the commands down. The rule "if anything errors, stop and ask, don't improvise".
  - **Ch 1, Backup check:** `git -C /etc/nixos status` and `git log origin/niri-rice..` both empty. One-line warning that a copy on the same disk doesn't count.
  - **Ch 2, Shrink:** `nh os switch` (rescue entry appears), reboot, pick it.
    - `lsblk -f` with the expected output to match.
    - `e2fsck -f /dev/nvme0n1p2`, then `resize2fs /dev/nvme0n1p2 470G`.
    - `parted /dev/nvme0n1 resizepart 2 500GiB`, then `resize2fs /dev/nvme0n1p2` (grows to fill).
    - `parted /dev/nvme0n1 mkpart gentoo btrfs 500GiB 100%`, then `mkfs.btrfs -L gentoo /dev/nvme0n1p3`.
    - `e2fsck -f` again, then reboot into NixOS. What to check after: `df -h /` shows ≈ 490G.
  - **Ch 3, Stage3 + chroot (NixOS host):**
    - Mount p3 at `/mnt/gentoo`, create the four subvolumes, remount `@` with `compress=zstd,noatime`, mount `@home` and `@var_tmp`. Tools come via `nix shell nixpkgs#btrfs-progs nixpkgs#gnupg`.
    - Download the latest `stage3-amd64-desktop-openrc` from distfiles.gentoo.org, with its `.asc`. Verify it with the Gentoo release key, then `tar xpvf … --xattrs-include='*.*' --numeric-owner -C /mnt/gentoo`.
    - Copy `/etc/resolv.conf` with `cp --dereference`, since it's a symlink on NixOS.
    - Mount proc, sys and dev (`--rbind` plus `--make-rslave`), and run.
    - `chroot /mnt/gentoo /bin/bash`, `source /etc/profile`.
    - Mount the ESP at `/efi` inside the chroot, not via `/boot`. Explain why it's shared and what Gentoo must never touch.
    - Teach how to re-enter the chroot after a reboot (the same mounts as one block).
  - Verify every URL and path against the live Gentoo site with the web-fetch agent before writing it.

- [ ] **Step 4: Add the README line** linking `docs/GENTOO-INSTALL.md`.

- [ ] **Step 5: Run the lint**

Run: `bash tests/gentoo-guide-test.sh`
Expected: all PASS.

- [ ] **Step 6: Commit**

```bash
git add docs/GENTOO-INSTALL.md tests/gentoo-guide-test.sh README.md
git commit -m "docs: Gentoo install guide, chapters 1-3 (backup, shrink, chroot)"
```

### Task 3: Guide chapter 4 (inside the chroot)

**Files:**
- Modify: `docs/GENTOO-INSTALL.md`
- Modify: `tests/gentoo-guide-test.sh`

**Interfaces:**
- Consumes: Task 2's labels, step format, mount points and subvolumes.
- Produces: user name `Zaion` (same as NixOS, separate account); hostname `gentoo`; ESP at `/efi`; `/etc/kernel/cmdline` = `root=LABEL=gentoo rootflags=subvol=@ rw`.

- [ ] **Step 1: Add the failing tests**
  - `test_guide_checks_esp_space_before_kernel`: a `df -h /efi` command appears before the first `emerge` of `gentoo-kernel-bin`.
  - `test_chroot_only_commands_are_in_chroot`: every block containing `emerge`, `passwd`, `useradd`, `rc-update`, `eselect` or `emerge-webrsync` is labelled `chroot` or `Gentoo (root)`.

- [ ] **Step 2: Run them to see them fail**

Run: `bash tests/gentoo-guide-test.sh`
Expected: FAIL on the two new tests.

- [ ] **Step 3: Write chapter 4**, with each step explained and checked, in this order:
  - **Portage:** `emerge-webrsync`, then `emerge --sync`.
  - **`make.conf`:**
    - `COMMON_FLAGS="-march=native -O2 -pipe"`.
    - `MAKEOPTS` chosen for 16 threads and 30G RAM. Explain the choice and add a note on adding swap for Rust/LLVM if builds die.
    - `VIDEO_CARDS="intel nvidia"`, `ACCEPT_LICENSE` for firmware and NVIDIA.
    - Global USE: `wayland X pipewire elogind networkmanager -systemd`. Keep X for Xwayland and Steam.
  - **Giants as binaries:** `dev-lang/rust-bin` before the world update, so Rust isn't compiled. `www-client/firefox-bin` gets noted for later. Explain why these two, and that the rest compiles.
  - **Profile:** `eselect profile set` to the OpenRC desktop profile, with a check that `eselect profile show` matches.
  - **World update:** `emerge -avuDN @world`. Explain why it takes a while.
  - **Basics:** timezone (confirm `Africa/Nairobi`), locale, hostname, `clock="UTC"` in `/etc/conf.d/hwclock`.
  - **fstab:** by `LABEL=gentoo` with `subvol=` options, ESP at `/efi`, nothing from NixOS.
  - **Firmware:** `sys-kernel/linux-firmware`, `sys-firmware/sof-firmware`, `sys-firmware/intel-microcode`.
  - **machine-id:** OpenRC stage3s may lack `/etc/machine-id`, and kernel-install needs one, so create it with `systemd-machine-id-setup` or `dbus-uuidgen --ensure=/etc/machine-id`. Use whichever the stage provides; verify on the day.
  - **Kernel:** `/etc/kernel/cmdline`, then `installkernel` with `USE="dracut systemd-boot"` in `package.use`, the `df -h /efi` check, then `gentoo-kernel-bin`.
    - You should see: a new `loader/entries/<machine-id>-<kver>.conf` and `bootctl list` (read-only) showing both Gentoo and NixOS entries.
  - **Users and services:** root password, user `Zaion` in `wheel,video,audio,input,seat` (only groups that exist), `app-admin/sudo` or `doas`. `rc-update add` for `elogind`, `NetworkManager` and `dbus`.
  - **Leave cleanly:** exit the chroot and unmount everything.

- [ ] **Step 4: Check every atom, USE flag and file path** against packages.gentoo.org and the Gentoo wiki (web-fetch agent). Fix anything that doesn't exist.

- [ ] **Step 5: Run the lint**

Run: `bash tests/gentoo-guide-test.sh`
Expected: all PASS.

- [ ] **Step 6: Commit**

```bash
git add docs/GENTOO-INSTALL.md tests/gentoo-guide-test.sh
git commit -m "docs: Gentoo install guide, chapter 4 (inside the chroot)"
```

### Task 4: Guide chapters 5–8 (first boot, GPU + compositors, cleanup, custom kernel)

**Files:**
- Modify: `docs/GENTOO-INSTALL.md`
- Modify: `tests/gentoo-guide-test.sh`

**Interfaces:**
- Consumes: Task 1's `rice.rescue.enable`; Task 3's user, ESP and cmdline.

- [ ] **Step 1: Add the failing tests**
  - `test_rescue_is_removed_at_the_end`: the guide contains `rice.rescue.enable = false;` in a chapter after the first-boot chapter.
  - `test_nvidia_uses_open_modules`: the guide sets `kernel-open` for `x11-drivers/nvidia-drivers`.
  - `test_entry_survives_switch_is_checked`: the first-boot chapter has the user run `nh os switch` in NixOS and then check that the Gentoo entry is still listed.

- [ ] **Step 2: Run them to see them fail**

Run: `bash tests/gentoo-guide-test.sh`
Expected: FAIL on the three new tests.

- [ ] **Step 3: Write chapters 5–8.**
  - **Ch 5, First boot:**
    - Pick the Gentoo entry, log in, and bring up Wi-Fi with `nmtui`.
    - Run a PipeWire check (`wpctl status` after starting `gentoo-pipewire-launcher`).
    - Reboot to NixOS, `nh os switch`, then confirm the Gentoo entry is still in the menu.
    - If Gentoo doesn't boot: edit the entry's cmdline with `e`, or go back to NixOS and re-enter the chroot (Task 2's block).
  - **Ch 6, GPU and compositors:**
    - `nvidia-drivers[kernel-open]`. Keep nvidia out of dracut with `omit_drivers`, and explain that the compositors run on Intel.
    - Mesa for the iGPU. A GURU overlay via `eselect repository enable guru`. A `package.accept_keywords` file listing only the mangowm, scenefx and wlroots atoms needed. Check on the day which mango ebuild is current, and write the pinned atom down.
    - Install `x11-wm/qtile[wayland]` and the mango atom, plus a terminal (foot).
    - Launch each from a TTY: `qtile start -b wayland` and `mango`. Teach how to quit each one with its default binds.
  - **Ch 7, Cleanup in NixOS:** set `rice.rescue.enable = false;` (for example in `configuration.nix`), switch, and check that `/boot/rescue` is gone and `df -h /boot` has its space back.
  - **Ch 8, Later: your own kernel:**
    - `sys-kernel/gentoo-sources`, then `make localmodconfig` from a running bin-kernel session as the start.
    - Build and install through installkernel. Keep `gentoo-kernel-bin` as the fallback entry, and remember the two-kernels-on-ESP limit.
    - A rule: never remove the bin kernel until the custom one has booted twice.

- [ ] **Step 4: Check every atom, USE flag and command** against packages.gentoo.org, the GURU tree, and the mangowm and qtile docs (web-fetch agent).

- [ ] **Step 5: Run the lint and the config tests**

Run: `bash tests/gentoo-guide-test.sh && bash tests/config-test.sh`
Expected: all PASS.

- [ ] **Step 6: Commit**

```bash
git add docs/GENTOO-INSTALL.md tests/gentoo-guide-test.sh
git commit -m "docs: Gentoo install guide, chapters 5-8 (first boot, compositors, cleanup, own kernel)"
```
