# Installing Gentoo next to NixOS

You type every command in this guide yourself, in a separate terminal. Each
step says **what** the command does, **why** it's there, and what **you
should see** when it worked. Read the explanation before you type, not after.

**What you end up with:** Gentoo (OpenRC) on its own btrfs partition, in the
same systemd-boot menu as NixOS, with a user, Wi-Fi, audio, and two
compositors (qtile and mangowm) you can start from a TTY. The rice comes
after, as a separate project.

**The one rule:** if a command prints an error you don't understand, **stop**.
Don't try variations or skip ahead. Copy the error and ask. Nearly
everything in Gentoo can be retried. The exception is chapter 2, where a
wrong guess can cost you NixOS.

## Where commands run

Every command block has a label saying where to type it:

- **Runs in: NixOS host (you)** — a normal terminal in NixOS, as yourself.
- **Runs in: NixOS host (root)** — a NixOS terminal after `sudo -i` (the
  prompt ends in `#`).
- **Runs in: rescue (RAM)** — the "NixOS rescue (RAM)" boot entry
  (chapter 2 only).
- **Runs in: chroot** — inside Gentoo while NixOS is still running. The
  prompt starts with `(chroot)`.
- **Runs in: Gentoo (root)** / **Gentoo (you)** — Gentoo booted for real.

Typing a command in the wrong place is the easiest mistake to make here.
`passwd` in the chroot sets Gentoo's root password. The same command on the
NixOS host changes **NixOS's** root password. Check the prompt before you
press Enter.

## How the disk will look

```
nvme0n1p1    1G    vfat   ESP — NixOS calls it /boot, Gentoo calls it /efi (shared)
nvme0n1p2  ~499G   ext4   NixOS (shrunk from 953G, 231G used)
nvme0n1p3  ~453G   btrfs  Gentoo (new)
```

The two systems share **only** the ESP, the small partition the firmware
reads boot entries from. NixOS owns its bootloader (systemd-boot). Gentoo
only drops its kernel and one boot entry next to NixOS's. Gentoo never
installs a bootloader.

## 1. Backup check

### 1.1 Make sure the rice is on GitHub

The riskiest step of this whole project is shrinking the NixOS partition in
chapter 2. It almost always goes fine, but a power cut halfway through can
leave the filesystem unreadable. What you care about keeping is the rice,
and that lives in `/etc/nixos`. Make sure GitHub has all of it.

**Runs in: NixOS host (you)**
```sh
git -C /etc/nixos status --short
git -C /etc/nixos log --oneline @{u}..
```

The first command lists changes you haven't committed. The second lists
commits you haven't pushed (`@{u}` means "the branch on GitHub this one
tracks"). If either prints anything, commit and `git push` first.

You should see: both commands print nothing at all.

A copy in another folder on the **same drive** doesn't count. If the resize
goes wrong, that copy goes with it. Anything else in `~` you'd miss (game
saves, photos) goes on a USB drive, your phone, or a cloud drive. That part
is up to you.

## 2. Shrink NixOS and make room for Gentoo

This chapter runs from a NixOS live system that loads **entirely into RAM**,
so the NVMe isn't in use and the ext4 filesystem can be shrunk. (ext4 can
grow while mounted but only shrinks while unmounted.) There's no browser in
the rescue system, so before you reboot, open this guide on your phone:
`https://github.com/sh2do/MyNixos/blob/niri-rice/docs/GENTOO-INSTALL.md`.
You can also write the commands from 2.4 to 2.9 on paper.

### 2.1 Put the rescue entry on the boot menu

`modules/boot/rescue.nix` builds a small NixOS live image (about 390 MiB) and
copies it onto the ESP with a "NixOS rescue (RAM)" boot entry. It's on by
default, so a normal switch installs it.

**Runs in: NixOS host (you)**
```sh
nh os switch
ls /boot/rescue
bootctl list | grep -A3 rescue
```

`bootctl list` only *reads* the boot entries. It changes nothing.

You should see: `bzImage  initrd` from `ls`, and an entry titled
`NixOS rescue (RAM)` in the `bootctl` output.

### 2.2 Boot the rescue system

Reboot. When the systemd-boot menu shows (you have 5 seconds), use the arrow
keys to pick **NixOS rescue (RAM)**, which is the last entry, and press
Enter. It takes a little longer than usual, because the whole system is
being copied into memory. It logs you in automatically as the user `nixos`.
Become root:

**Runs in: rescue (RAM)**
```sh
sudo -i
```

You should see: a prompt like `[root@nixos:~]#`. If the screen text is tiny,
`setfont ter-v32n` makes it bigger.

### 2.3 Check the disk isn't in use

**Runs in: rescue (RAM)**
```sh
findmnt /dev/nvme0n1p2
```

`findmnt` lists where a device is mounted. In the rescue system the NixOS
partition shouldn't be mounted anywhere. That's the whole reason we're here.

You should see: no output at all. If it prints a mount point, stop and ask.

### 2.4 Look before you cut

From here on, every command names a partition. Make sure the names match
the disk you think you have.

**Runs in: rescue (RAM)**
```sh
lsblk -f /dev/nvme0n1
```

`lsblk -f` lists the disk's partitions with their filesystems.

You should see: two partitions and nothing else.

```
nvme0n1
├─nvme0n1p1  vfat   ...   (the ESP, 1G — never touch this one)
└─nvme0n1p2  ext4   ...   (NixOS)
```

If the disk isn't called `nvme0n1`, or there are more partitions, stop.

### 2.5 Check the filesystem

**Runs in: rescue (RAM)**
```sh
e2fsck -f /dev/nvme0n1p2
```

`e2fsck` checks an ext4 filesystem for damage, and `-f` forces a full check
even if it looks clean. `resize2fs` refuses to shrink a filesystem that
hasn't just been checked, and you wouldn't want to move data around on a
damaged one anyway. It runs five passes and takes a minute or two.

You should see: five `Pass` lines, then a summary like
`/dev/nvme0n1p2: ... files, ... blocks`, with no question asking you to fix
anything. If it asks to fix something, answer `y`, then run the command
again until it's clean.

### 2.6 Shrink the filesystem

**Runs in: rescue (RAM)**
```sh
resize2fs /dev/nvme0n1p2 470G
```

This packs the filesystem into its first 470 GiB (`G` here means GiB),
moving any data that lives past that point. You use 231G, so there's plenty
of room. It goes deliberately **below** the 500 GiB the partition will end
at, so that when the partition shrinks next it can't cut into the
filesystem. That safety gap gets filled back in at 2.8. This step can take
several minutes. Don't interrupt it.

You should see:
`The filesystem on /dev/nvme0n1p2 is now 123207680 (4k) blocks long.`

### 2.7 Shrink the partition

**Runs in: rescue (RAM)**
```sh
parted /dev/nvme0n1 resizepart 2 500GiB
parted /dev/nvme0n1 unit GiB print
```

The filesystem and the partition are two different things. The partition is
a slot in the partition table ("partition 2 runs from here to here"). The
filesystem is what's written inside that slot. Step 2.6 made the filesystem
smaller, and this moves the partition's **end** to 500 GiB from the start of
the disk. `parted` will warn: `Shrinking a partition can cause data loss,
are you sure you want to continue?` Type `Yes`. The filesystem already ends
at about 471 GiB, so nothing is lost. The second command shows the table.

You should see: partition 2 with `End` at `500GiB`, and free space after it.

### 2.8 Grow the filesystem back to fill the partition

**Runs in: rescue (RAM)**
```sh
resize2fs /dev/nvme0n1p2
e2fsck -f /dev/nvme0n1p2
```

With no size given, `resize2fs` grows the filesystem to fill its partition,
closing the safety gap from 2.6. The second check confirms it's all healthy.

You should see: `resize2fs` reporting a new, larger block count, then a clean
`e2fsck` like in 2.5.

### 2.9 Make and format the Gentoo partition

**Runs in: rescue (RAM)**
```sh
parted /dev/nvme0n1 mkpart gentoo btrfs 500GiB 100%
lsblk -f /dev/nvme0n1
mkfs.btrfs -L gentoo /dev/nvme0n1p3
```

`mkpart` creates partition 3 in the free space, named `gentoo`. The `btrfs`
word only sets the partition's type hint; it doesn't format anything.
**Check the `lsblk` output before the third command.** `nvme0n1p3` must be
the new, empty partition. `mkfs.btrfs` writes an empty btrfs filesystem with
the label `gentoo`, which later steps use instead of device names.

You should see: `lsblk` showing `nvme0n1p3` with no filesystem, then
`mkfs.btrfs` ending with a summary that includes `Label: gentoo`.

### 2.10 Back to NixOS

**Runs in: rescue (RAM)**
```sh
reboot
```

Let the menu pick the default (NixOS), log in as usual, and check the result:

**Runs in: NixOS host (you)**
```sh
df -h /
lsblk -f /dev/nvme0n1
```

You should see: `/` with a size of about 490G and everything where you left
it, and `nvme0n1p3` showing `btrfs` with the label `gentoo`. The hard part is
over.

## 3. Unpack Gentoo and step inside

Everything from here runs from your normal NixOS desktop, so you can keep
this guide and a browser open. Gentoo is installed from a **stage3**: a
tarball of a minimal working Gentoo system (compiler, Portage, OpenRC, basic
tools). You unpack it onto the new partition, then use `chroot` to "step
inside" it. Commands then run against Gentoo's files, with NixOS's kernel
underneath.

### 3.1 Get a root shell with the tools you need

**Runs in: NixOS host (you)**
```sh
sudo -i
nix shell nixpkgs#btrfs-progs nixpkgs#gnupg
```

`nix shell` puts `btrfs` and `gpg` on your PATH for this shell only.
Nothing gets installed into NixOS.

You should see: a root prompt (ending in `#`), and `btrfs --version` works.

### 3.2 Create the btrfs subvolumes

**Runs in: NixOS host (root)**
```sh
mkdir -p /mnt/gentoo
mount LABEL=gentoo /mnt/gentoo
btrfs subvolume create /mnt/gentoo/@
btrfs subvolume create /mnt/gentoo/@home
btrfs subvolume create /mnt/gentoo/@var_tmp
btrfs subvolume create /mnt/gentoo/@snapshots
umount /mnt/gentoo
```

A btrfs **subvolume** is a separate tree inside one filesystem. Each one can
be mounted on its own and snapshotted on its own, and they all share the
partition's free space. The `@` names are just a convention:

- `@` becomes Gentoo's `/`.
- `@home` becomes `/home`, so rolling back the system later won't roll back
  your files.
- `@var_tmp` becomes `/var/tmp`, where Portage compiles. Build leftovers
  don't belong in snapshots.
- `@snapshots` stays empty for now. The recovery project uses it later.

You should see: four `Create subvolume '/mnt/gentoo/@…'` lines.

### 3.3 Mount Gentoo's tree

**Runs in: NixOS host (root)**
```sh
mount -o subvol=@,compress=zstd,noatime LABEL=gentoo /mnt/gentoo
mkdir -p /mnt/gentoo/home /mnt/gentoo/var/tmp /mnt/gentoo/efi
mount -o subvol=@home,compress=zstd,noatime LABEL=gentoo /mnt/gentoo/home
mount -o subvol=@var_tmp,noatime LABEL=gentoo /mnt/gentoo/var/tmp
mount --bind /boot /mnt/gentoo/efi
findmnt -R /mnt/gentoo
```

- `compress=zstd` compresses files transparently as they're written. It
  saves space, and on an NVMe it costs almost nothing.
- `noatime` stops btrfs writing a timestamp every time a file is read.
- `/var/tmp` skips compression, because build files are short-lived.
- The last mount makes the shared ESP (NixOS's `/boot`) appear at Gentoo's
  `/efi`. Gentoo's kernel install needs it there later.

You should see: `findmnt` printing a tree with `/mnt/gentoo`, `/home`,
`/var/tmp` and `/efi` under it.

### 3.4 Download the stage3

**Runs in: NixOS host (root)**
```sh
cd /mnt/gentoo
B=https://distfiles.gentoo.org/releases/amd64/autobuilds/current-stage3-amd64-desktop-openrc
S=$(curl -s $B/latest-stage3-amd64-desktop-openrc.txt | grep -o 'stage3-amd64-desktop-openrc-[0-9TZ]*\.tar\.xz' | head -1)
echo "$S"
curl -O "$B/$S" -O "$B/$S.asc"
```

The `desktop-openrc` stage3 is built for the desktop profile with OpenRC,
which saves you rebuilding much of it later. Gentoo publishes a new one each
week, and `latest-….txt` names the current file. `$B` and `$S` are just
shell variables to save typing. The `.asc` file is the signature.

You should see: a filename like `stage3-amd64-desktop-openrc-20261122T164601Z.tar.xz`,
then two downloads, the big one about 850 MiB.

### 3.5 Check the signature

**Runs in: NixOS host (root)**
```sh
gpg --auto-key-locate=clear,nodefault,wkd --locate-keys releng@gentoo.org
gpg --verify "$S.asc" "$S"
```

The first command fetches Gentoo's release-engineering key straight from
gentoo.org (that's what WKD means). The second checks that the tarball was
signed by that key and hasn't been changed since. That matters because
you're about to run its contents as root. Compare the fingerprint `gpg`
prints with the one on https://www.gentoo.org/downloads/signatures/.

You should see: `Good signature from "Gentoo Linux Release Engineering
(Automated Weekly Release Key)"`. A `WARNING: This key is not certified
with a trusted signature` line is normal: it only means you haven't
personally vouched for the key. `BAD signature` means stop.

### 3.6 Unpack it

**Runs in: NixOS host (root)**
```sh
tar xpvf "$S" --xattrs-include='*.*' --numeric-owner -C /mnt/gentoo
rm "$S" "$S.asc"
ls /mnt/gentoo
```

- `x` extracts, `p` keeps permissions, `v` lists each file as it goes, and
  `f` reads from the file.
- `--xattrs-include` keeps extended attributes, such as the capabilities
  that let `ping` work without root.
- `--numeric-owner` matters on NixOS: the files belong to Gentoo's users,
  and this stops `tar` from matching them by name to NixOS's users.

You should see: a few minutes of filenames scrolling, then `ls` showing a
normal Linux root (`bin etc home lib usr var …`).

### 3.7 Give it DNS and the kernel's filesystems

**Runs in: NixOS host (root)**
```sh
cp --dereference /etc/resolv.conf /mnt/gentoo/etc/
mount --types proc /proc /mnt/gentoo/proc
mount --rbind /sys /mnt/gentoo/sys
mount --make-rslave /mnt/gentoo/sys
mount --rbind /dev /mnt/gentoo/dev
mount --make-rslave /mnt/gentoo/dev
mount --bind /run /mnt/gentoo/run
mount --make-slave /mnt/gentoo/run
```

- On NixOS, `/etc/resolv.conf` is a symlink. `--dereference` copies the
  actual file, so the chroot gets a working DNS server list.
- `/proc`, `/sys` and `/dev` are how programs talk to the running kernel.
  The chroot has the same kernel as NixOS, so it borrows NixOS's.
- `--make-rslave` lets mounts flow from NixOS into the chroot but not back
  out, so unmounting the chroot later can't unmount anything NixOS needs.
- The handbook also has a fix for hosts where `/dev/shm` is a symlink. On
  NixOS it's a real directory, so you don't need it.

You should see: no output (silence means success for `mount`), and
`ls /mnt/gentoo/proc` showing numbered directories.

### 3.8 Step inside

**Runs in: NixOS host (root)**
```sh
chroot /mnt/gentoo /bin/bash
```

**Runs in: chroot**
```sh
source /etc/profile
export PS1="(chroot) ${PS1}"
cat /etc/os-release | head -2
```

`chroot` starts a shell with `/mnt/gentoo` as its `/`. From here on, `/etc`
is Gentoo's `/etc`. `source /etc/profile` loads Gentoo's environment, and the
`PS1` line puts `(chroot)` in your prompt so you always know where you are.

You should see: a prompt starting with `(chroot)`, and `NAME="Gentoo"`.

### 3.9 Getting back in later

The install takes a few sessions. After a reboot the mounts are gone, and
this block rebuilds them and steps back in:

**Runs in: NixOS host (root)**
```sh
mount -o subvol=@,compress=zstd,noatime LABEL=gentoo /mnt/gentoo
mount -o subvol=@home,compress=zstd,noatime LABEL=gentoo /mnt/gentoo/home
mount -o subvol=@var_tmp,noatime LABEL=gentoo /mnt/gentoo/var/tmp
mount --bind /boot /mnt/gentoo/efi
cp --dereference /etc/resolv.conf /mnt/gentoo/etc/
mount --types proc /proc /mnt/gentoo/proc
mount --rbind /sys /mnt/gentoo/sys && mount --make-rslave /mnt/gentoo/sys
mount --rbind /dev /mnt/gentoo/dev && mount --make-rslave /mnt/gentoo/dev
mount --bind /run /mnt/gentoo/run && mount --make-slave /mnt/gentoo/run
chroot /mnt/gentoo /bin/bash
```

Then `source /etc/profile` and the `PS1` line again. To leave cleanly, type
`exit`, then:

**Runs in: NixOS host (root)**
```sh
umount -R /mnt/gentoo
```

`-R` unmounts everything under `/mnt/gentoo`, innermost first.

You should see: no errors. If it says `target is busy`, a shell is still
`cd`'d inside. `cd /` there and try again.

## 4. Inside the chroot: build the system

Everything in this chapter runs at the `(chroot)` prompt. This is where you
meet **Portage**, Gentoo's package manager. It builds packages from source
recipes called **ebuilds**, using choices you write in `/etc/portage/`. The
editor is `nano`: Ctrl+O saves, Ctrl+X quits.

### 4.1 Get the package tree

**Runs in: chroot**
```sh
emerge-webrsync
emerge --sync
```

The "Gentoo repository" is a big tree of ebuilds in `/var/db/repos/gentoo`.
`emerge-webrsync` downloads a signed snapshot of it, and `emerge --sync`
brings it fully up to date. A warning that `/var/db/repos/gentoo` is missing
on the first run is expected.

You should see: the snapshot verified and unpacked, then the sync finishing
with no errors. `ls /var/db/repos/gentoo` lists categories like
`app-editors` and `sys-kernel`.

### 4.2 Tell Portage how to build: make.conf

**Runs in: chroot**
```sh
nano /etc/portage/make.conf
```

Keep the lines already there. Change or add these:

```
COMMON_FLAGS="-march=native -O2 -pipe"
MAKEOPTS="-j12 -l14"
VIDEO_CARDS="intel nvidia"
ACCEPT_LICENSE="-* @FREE @BINARY-REDISTRIBUTABLE"
USE="wayland X pipewire elogind networkmanager dbus -systemd"
GRUB_PLATFORMS=""
```

- **`COMMON_FLAGS`:** compiler settings for C and C++. `-march=native`
  builds for exactly your CPU (Arrow Lake). The catch is that the binaries
  won't run on an older CPU, which is fine for a laptop.
- **`MAKEOPTS`:** how many compile jobs run at once. You have 16 threads and
  30G RAM. `-j12` leaves room, because some C++ builds (LLVM, which Mesa
  needs) use about 2G per job. `-l14` holds back new jobs when the machine
  is already busy. If a big build dies with "Killed" or
  `internal compiler error`, that's the RAM running out: lower `-j` and
  retry.
- **`VIDEO_CARDS`:** which GPU drivers Mesa and friends build for.
- **`ACCEPT_LICENSE`:** free software, plus firmware and microcode that
  may be redistributed. NVIDIA's licence gets its own exception later, so
  you see it happen.
- **`USE`:** the heart of Gentoo. USE flags are switches that turn optional
  features on or off for every package. These say: yes to Wayland, X (for
  Xwayland and Steam), PipeWire audio, elogind, NetworkManager and D-Bus,
  and no to systemd integration. Your profile already sets many flags. This
  line only adds to it or overrides it.
- **`GRUB_PLATFORMS`:** empty, so nothing pulls in a GRUB build for you.

You should see: `grep -E 'MAKEOPTS|^USE' /etc/portage/make.conf` printing
your two lines.

### 4.3 Pick the profile

**Runs in: chroot**
```sh
eselect profile list | grep 'amd64/23.0/desktop'
eselect profile set default/linux/amd64/23.0/desktop
eselect profile show
```

A **profile** is a preset of USE flags and defaults. `desktop` turns on what
graphical systems usually want. Plain `23.0/desktop` is the OpenRC one. The
`systemd` variants say so in their name. `eselect` is Gentoo's tool for
picking between alternatives like this.

You should see: `eselect profile show` printing
`default/linux/amd64/23.0/desktop`.

### 4.4 Take the giants prebuilt

**Runs in: chroot**
```sh
emerge --ask --oneshot dev-lang/rust-bin
```

Compiling the Rust compiler takes an hour or more and teaches you nothing,
and lots of packages need Rust to build. `rust-bin` is the official binary
build. With it installed, Portage uses it to satisfy "needs Rust" instead of
compiling `dev-lang/rust`. `--oneshot` means "don't add it to my world
list", because it's only here as a dependency. Firefox gets the same
treatment later (`www-client/firefox-bin`). Everything else compiles.

You should see: `emerge` showing the one package and asking
`Would you like to merge these packages?`. Answer `Yes`, and it finishes
with no errors.

### 4.5 Rebuild the world with your choices

**Runs in: chroot**
```sh
emerge --ask --verbose --update --deep --newuse @world
```

`@world` is everything you've asked for, plus the system set.
`--update --deep --newuse` means: update it all, including dependencies of
dependencies, and rebuild anything whose USE flags just changed. Read the
list before you say yes. `N` marks new packages, `U` updates, and `R`
rebuilds. Flags in the brackets show what's on, and a `%` or `*` marks a
flag that changed. Expect it to take one to three hours. You can use NixOS
normally while it runs.

You should see: the job counter count down, and the run ending in a
`>>> Auto-cleaning packages...` message with no `ERROR`. If a package fails,
the error points to a `build.log`. Read the last 30 lines and ask.

### 4.6 Timezone, locale, hostname, clock

**Runs in: chroot**
```sh
ln -sf ../usr/share/zoneinfo/Africa/Nairobi /etc/localtime
nano /etc/locale.gen
locale-gen
eselect locale list
eselect locale set en_US.utf8
echo gentoo > /etc/hostname
echo 'hostname="gentoo"' > /etc/conf.d/hostname
grep '^clock' /etc/conf.d/hwclock
env-update && source /etc/profile && export PS1="(chroot) ${PS1}"
```

- **Timezone:** check that `Africa/Nairobi` is yours. `ls /usr/share/zoneinfo/Africa`
  lists the zones. `/etc/localtime` is a link to your zone's file.
- **Locale:** in `locale.gen`, uncomment `en_US.UTF-8 UTF-8` (and any others
  you want). `locale-gen` builds them, and `eselect locale` picks the
  default.
- **Hostname:** it goes in two files. NetworkManager on OpenRC only reads
  `/etc/conf.d/hostname`.
- **Clock:** both systems keep the hardware clock in UTC, so their times
  agree.
- **The last line:** reloads the environment so the new locale takes
  effect.

You should see: `clock="UTC"` from the `grep`, and a `(chroot)` prompt
again after the last line.

### 4.7 Write fstab

**Runs in: chroot**
```sh
blkid -s UUID -o value /dev/nvme0n1p1
nano /etc/fstab
```

`/etc/fstab` tells Gentoo what to mount at boot. `blkid` prints the ESP's
UUID (something like `A1B2-C3D4`). Put it in the last line:

```
LABEL=gentoo     /          btrfs  subvol=@,compress=zstd,noatime        0 0
LABEL=gentoo     /home      btrfs  subvol=@home,compress=zstd,noatime    0 0
LABEL=gentoo     /var/tmp   btrfs  subvol=@var_tmp,noatime               0 0
UUID=A1B2-C3D4   /efi       vfat   umask=0077,noatime                    0 2
```

The columns are: what to mount, where, the filesystem type, options, a
legacy dump flag, and the fsck order. NixOS's partition is **not** listed.
Gentoo has no business mounting it.

You should see: `findmnt --verify --tab-file /etc/fstab` reporting no errors
(warnings about the current mounts are fine inside the chroot).

### 4.8 Firmware, microcode and tools

**Runs in: chroot**
```sh
emerge --ask sys-kernel/linux-firmware sys-firmware/sof-firmware sys-firmware/intel-microcode sys-fs/btrfs-progs sys-fs/dosfstools
```

- `linux-firmware` holds blobs the kernel loads into hardware, including
  your Wi-Fi card (`iwlwifi`) and GPUs.
- `sof-firmware` is for your Intel audio, which runs on a small DSP that
  needs its own firmware.
- `intel-microcode` fixes CPU bugs at boot.
- `btrfs-progs` and `dosfstools` are the tools for Gentoo's own filesystems.

You should see: all five merged with no errors.

### 4.9 Set up the kernel install (boot entry plumbing)

**Runs in: chroot**
```sh
mkdir -p /etc/portage/package.use
printf '%s\n' 'sys-apps/systemd-utils boot kernel-install' 'sys-kernel/installkernel systemd systemd-boot dracut' > /etc/portage/package.use/installkernel
echo 'root=LABEL=gentoo rootflags=subvol=@ rw quiet' > /etc/kernel/cmdline
mkdir -p /etc/cmdline.d
ln -s /etc/kernel/cmdline /etc/cmdline.d/00-installkernel.conf
mkdir -p /etc/dracut.conf.d
printf '%s\n' 'hostonly="yes"' 'add_dracutmodules+=" btrfs "' 'omit_drivers+=" nvidia nvidia_drm nvidia_modeset nvidia_uvm "' > /etc/dracut.conf.d/gentoo.conf
sha256sum /efi/EFI/systemd/systemd-bootx64.efi | tee /root/sd-boot-before.sha256
```

Everything here happens before a kernel exists:

- **`package.use`** sets USE flags for single packages. `installkernel` is
  what runs after a kernel is built. These flags make it write a standard
  systemd-boot entry and build an initramfs with dracut.
- **`/etc/kernel/cmdline`** is the kernel command line in Gentoo's entry:
  the root is the partition labelled `gentoo`, subvolume `@`. The
  `cmdline.d` link is a second place installkernel reads it from, and the
  handbook keeps the two linked.
- **The dracut config:** dracut builds the **initramfs**, the tiny early
  system that mounts the real root.
  - `hostonly` includes only the drivers this machine needs, so it stays
    small on the shared ESP.
  - `btrfs` makes sure it can mount your root.
  - NVIDIA stays out, because the desktop runs on the Intel GPU.
- **The `sha256sum` line** records a fingerprint of NixOS's bootloader
  binary. Nothing here should replace it. You compare in 4.10 to be sure.

You should see: `cat /etc/kernel/cmdline` printing the line, and a hash
saved in `/root/sd-boot-before.sha256`.

### 4.10 Install the kernel

**Runs in: chroot**
```sh
df -h /efi
emerge --ask sys-kernel/gentoo-kernel-bin
ls /efi/loader/entries/
sha256sum -c /root/sd-boot-before.sha256
```

- **`df -h /efi` first:** the ESP is shared and only 1G. Gentoo's kernel
  plus initramfs is roughly 60–100M, so you want at least 200M free. If
  it's less, stop. Disabling the rescue entry (chapter 7) gives back about
  390M.
- **`gentoo-kernel-bin`** is Gentoo's prebuilt distribution kernel. You
  start on it so the hardware is known to work. Your own kernel comes in
  chapter 8. Installing it triggers installkernel, which runs dracut and
  writes the entry.

You should see:
- `ls` listing a new `gentoo-<version>.conf` next to the `nixos-*.conf`
  entries;
- `cat /efi/loader/entries/gentoo-*.conf` showing your cmdline;
- `sha256sum -c` printing `OK`.

If it prints `FAILED`, Gentoo replaced the loader binary. That's harmless
(it's the same systemd-boot, and it reads every entry), but tell me, and
NixOS's next switch will reinstall its own.

### 4.11 Users, sudo and services

**Runs in: chroot**
```sh
passwd
useradd -m -G wheel,audio,video,input -s /bin/bash Zaion
passwd Zaion
emerge --ask app-admin/sudo net-misc/networkmanager media-video/pipewire media-video/wireplumber
EDITOR=nano visudo
rc-update add elogind boot
rc-update add dbus default
rc-update add NetworkManager default
```

- **`passwd`** (no name) sets Gentoo's **root** password. Check the prompt
  says `(chroot)`.
- **`useradd`** makes your user.
  - `-m` creates `/home/Zaion` (on the `@home` subvolume).
  - `wheel` lets you use sudo.
  - `audio`, `video` and `input` give access to the devices.
  - This is a separate account from your NixOS one, even with the same name.
- **`visudo`** edits sudo's rules safely: it refuses to save a broken file.
  Uncomment the line `%wheel ALL=(ALL:ALL) ALL`.
- **`rc-update add <service> <runlevel>`** is OpenRC's "enable at boot".
  - A **runlevel** is a named set of services. `boot` comes up first and
    `default` after it.
  - `elogind` tracks logins and seats, which compositors need to get the
    GPU and input.
  - `dbus` is the message bus desktop programs talk over.
  - `NetworkManager` brings up Wi-Fi.
- **PipeWire** is installed now and gets switched on per-user once you've
  booted (chapter 5).

You should see: `rc-update show` listing `elogind` under `boot`, and `dbus`
and `NetworkManager` under `default`.

### 4.12 Leave the chroot

**Runs in: chroot**
```sh
exit
```

**Runs in: NixOS host (root)**
```sh
umount -R /mnt/gentoo
```

You should see: the `(chroot)` prompt gone, and `umount` finishing quietly.
Gentoo is installed. Next is booting it for real.
