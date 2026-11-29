# Gentoo dual-boot install — design

Date: 2026-11-28
Status: awaiting approval

## Intent

Gentoo goes on the same NVMe as NixOS, as an **experiment**: a second distro
to learn more Linux and more ricing on, with plenty of free time to spend.
NixOS stays the daily driver. This is the first of three projects, in order:

1. **This one: the install.** A booting Gentoo with both compositors installed.
2. The rice for qtile and mangowm (Hyprland ruled out: too many issues).
3. A recovery setup for Gentoo.

## Goals

- Gentoo installed on its own partition, bootable from the existing
  systemd-boot menu, next to NixOS.
- **No USB stick at any point.** The one offline step (shrinking the NixOS
  ext4 root) runs from a NixOS live system loaded into RAM from `/boot`.
- The user types the Gentoo install themselves, from a **written guide** they
  follow in a separate terminal. Every step says what it does and why, and
  what they should see when it worked. Learning is the point.
- At the end: a user account, Wi-Fi, audio, both compositors (qtile on
  Wayland, mangowm) launchable from a TTY with their default configs.

## Non-goals

- The rice itself (project 2). No bars, themes, launchers, or display manager
  styling here.
- Recovery and snapshot tooling (project 3). The filesystem is chosen so that
  project has something to build on, but nothing is set up for it here.
- A custom kernel during the install. It comes after there is a working
  desktop (see Kernel below).
- Porting the custom `hp-wmi-omen` module (Omen RGB) to Gentoo.
- Sharing `/home` between the two systems.

## Anti-goals (failure even if Gentoo boots)

- **NixOS damaged in any way**: its data, its boot entries, its ability to
  `nh os switch`. The worst case of the whole experiment must be "wipe the
  Gentoo partition and its boot entry".
- Gentoo taking ownership of the bootloader (e.g. running `bootctl install`).
- A guide that is a wall of commands to paste without understanding.

## Constraints (from the machine)

- Disk: `nvme0n1` 953.9G. `p1` 1G vfat ESP at `/boot` (112M used, systemd-boot,
  managed by NixOS, `configurationLimit = 10`). `p2` 952.9G ext4 NixOS root,
  231G used. No unallocated space yet.
- CPU: Intel Core Ultra 9 285H (Arrow Lake, 16 threads). RAM 30G, NixOS uses
  zram swap.
- GPUs: Intel Arc iGPU (`8086:7d51`, i915) and NVIDIA RTX 5070 Laptop
  (Blackwell, `10de:2d18`). Blackwell requires NVIDIA's open kernel modules.
- Wi-Fi: Intel `iwlwifi` (`8086:7740`). Audio: Intel SOF
  (`sof-audio-pci-intel-mtl`) → needs `sof-firmware`.
- The user runs root commands themselves; Claude never runs `sudo`.

## Approaches considered

1. **Rescue-in-RAM shrink + install from inside NixOS via chroot.** A NixOS
   netboot image (kernel + initrd containing the whole live system) is copied
   to the ESP with a one-off systemd-boot entry. Boot it, shrink ext4, create
   the Gentoo partition. Back in NixOS, unpack the stage3 and chroot.
   **Chosen.** No USB, and the user does the install from their own desktop
   with a browser and Claude open.
2. **Gentoo minimal ISO from USB.** Ruled out by the user (no USB), and it
   puts the whole install in a bare console.
3. **Gentoo live image booted from the ESP.** Same trick as 1 but with a
   second unfamiliar environment; only the shrink needs to be offline, and
   the NixOS image already covers it.

## Decisions

### Made by the user
- OpenRC, not systemd (learn something different from NixOS).
- Compile most things from source; use prebuilt `-bin` packages only for the
  few giants that teach nothing (e.g. Firefox, Rust).
- Prebuilt kernel first, custom kernel later.
- Some breakage is acceptable; `~amd64` only where needed (mangowm, scenefx).
- The user types everything, from a guide.
- **Backup is a short note, not a gate.** What matters to the user is the
  rice, which is already in the GitHub repo. The guide checks that
  `/etc/nixos` is committed and pushed before the shrink, and says that a copy
  on the same disk doesn't survive a failed resize. Anything else in `~` is
  the user's own call.
- **No encryption** on the Gentoo partition (NixOS isn't encrypted either).
- Window managers: qtile and mangowm.

### Proposed by Claude, not objected to
- **Btrfs** for the Gentoo partition (snapshots before risky updates; base for
  project 3).
- **Split ≈ 500G NixOS / ≈ 450G Gentoo.**

### Claude's calls (correct any)
- **Boot:** share the existing ESP and systemd-boot. In Gentoo the ESP mounts
  at `/efi`. `sys-kernel/installkernel` with `systemd-boot` + `dracut` writes
  standard boot entries (`loader/entries/<machine-id>-<kver>.conf`). NixOS's
  builder only prunes `nixos-*` entries, so Gentoo's survive switches. Gentoo
  never runs `bootctl install`. Keep at most two Gentoo kernels on the ESP.
- **Kernel:** `sys-kernel/gentoo-kernel-bin` during the install. Building a
  custom kernel is a follow-up chapter of the guide, done once the desktop
  works, with the bin kernel kept as a fallback entry.
- **NVIDIA:** `x11-drivers/nvidia-drivers` with `kernel-open`. Compositors
  run on the Intel iGPU (same split as the NixOS niri setup); the dGPU is for
  games. NVIDIA modules stay out of the initramfs.
- **Session plumbing on OpenRC:** `elogind` for seats, PipeWire + WirePlumber
  started per-session (`gentoo-pipewire-launcher`), NetworkManager for Wi-Fi.
- **Profile:** `default/linux/amd64/23.0/desktop` (OpenRC), stage3
  `stage3-amd64-desktop-openrc`.
- **mangowm:** from the GURU overlay, pinned to one of the two ebuilds
  (`gui-wm/mangowm`, upstream `mangowm/mango`) after checking which is current
  on the day; needs `gui-libs/scenefx` and wlroots 0.19.
- **qtile:** `x11-wm/qtile` from the main tree with `USE=wayland`.
- **Clock:** UTC hardware clock on both. Timezone `Africa/Nairobi` (from the
  NixOS weather default); the guide asks the user to confirm.
- **Separate everything:** own `/home`, own users, own machine-id. NixOS's
  partition is never mounted read-write from Gentoo.

## What gets made

1. **A NixOS module, `modules/boot/rescue.nix`**, imported from the flake. It
   builds the netboot-minimal image from the flake's own `nixpkgs` and puts
   its kernel and initrd on the ESP with a "NixOS rescue (RAM)" entry. Before
   the user switches: confirm it builds and that its size fits the ESP's free
   space with room to spare. It is removed (or disabled) once the shrink is
   done, to give the ESP space back.
2. **The guide, `docs/GENTOO-INSTALL.md`**, in chapters:
   1. Backup check: `/etc/nixos` committed and pushed; a one-line warning that
      copies on the same disk don't count.
   2. Switch to the rescue module, boot it, shrink ext4 and the partition,
      grow ext4 back to fit, create and format the btrfs partition. Includes
      what to do if a step errors (stop, don't improvise).
   3. Back in NixOS: mount, subvolumes, fetch and verify the stage3, unpack,
      chroot.
   4. Inside the chroot: Portage, `make.conf`, profile, the world update,
      locale, timezone, fstab, kernel + firmware, installkernel/boot entry,
      users, network, elogind, PipeWire.
   5. First boot into Gentoo from the systemd-boot menu.
   6. GPU drivers, then qtile and mangowm; launch each from a TTY.
   7. Remove the rescue entry from NixOS.
   8. Later: build a custom kernel.
   Chapter 2 runs in a bare console with no browser, so it is kept short and
   self-contained: the user reads it from the GitHub copy on their phone (or
   writes the handful of commands down).
   Each step: the command(s), a plain explanation, and a "you should see"
   check. Commands are marked by where they run: **NixOS host (root)**,
   **rescue (RAM)**, or **chroot**.

## Left to the builder

- The exact btrfs subvolume layout (keep it simple; the build directory
  `/var/tmp/portage` likely outside snapshots).
- `COMMON_FLAGS`, `MAKEOPTS` (16 threads vs 30G RAM; Rust/LLVM builds are
  memory-hungry), and the global USE flags. Keep X support: Xwayland and Steam
  need it.
- Which giants get `-bin` beyond Firefox and Rust, keeping the list short.
- Exact shrink sizes (shrink ext4 below the target, then grow to fill).
- Verifying package names, slots and USE flags against the live tree when
  writing the guide; the guide must not cite something that doesn't exist.
