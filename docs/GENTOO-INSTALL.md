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
`setfont -d` doubles its size.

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
```

**Runs in: NixOS host (root)**
```sh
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
`$S` only lives in this shell. If the terminal closes before 3.6, do 3.1
again, `cd /mnt/gentoo`, and get it back with `S=$(ls stage3-*.tar.xz)`.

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
export TERM=xterm-256color
cat /etc/os-release | head -2
```

`chroot` starts a shell with `/mnt/gentoo` as its `/`. From here on, `/etc`
is Gentoo's `/etc`. `source /etc/profile` loads Gentoo's environment, and the
`PS1` line puts `(chroot)` in your prompt so you always know where you are.
The chroot inherits your NixOS terminal's `TERM` (`foot`, `kitty` or
`ghostty`), and Gentoo may not have a description for it yet, so `nano`
would refuse to start. `xterm-256color` is one every system knows.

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
mountpoint /mnt/gentoo/dev/shm && mountpoint /mnt/gentoo/dev/pts
chroot /mnt/gentoo /bin/bash
```

The `mountpoint` line checks `/dev`'s own submounts came along. Builds
need both. If either says `is not a mountpoint`, run
`mount --bind /dev/shm /mnt/gentoo/dev/shm` (or `pts`) before going in.

Then, inside:

**Runs in: chroot**
```sh
source /etc/profile
export PS1="(chroot) ${PS1}"
export TERM=xterm-256color
```

To leave cleanly, type `exit`, then:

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

### 4.4 Tell Portage what your CPU can do

**Runs in: chroot**
```sh
emerge --ask --oneshot app-portage/cpuid2cpuflags
mkdir -p /etc/portage/package.use
cpuid2cpuflags > /etc/portage/package.use/00cpu-flags
cat /etc/portage/package.use/00cpu-flags
```

Some packages have hand-written fast paths for CPU features like AVX2 or
AES. `cpuid2cpuflags` asks your CPU which features it has and prints them
as a ready-made line: `*/*` means every package, and the rest sets
`CPU_FLAGS_X86`. (Older versions left the `*/*` off, so old guides add it
by hand. With today's version that doubles it.) This has to happen before
the big rebuild in 4.6, so nothing gets built twice.

You should see: a line starting `*/* CPU_FLAGS_X86: aes avx avx2 …`.

### 4.5 Take the giants prebuilt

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

### 4.6 Rebuild the world with your choices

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

### 4.7 Timezone, locale, hostname, clock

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

### 4.8 Write fstab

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

### 4.9 Firmware, microcode and tools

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

### 4.10 Set up the kernel install (boot entry plumbing)

**Runs in: chroot**
```sh
mkdir -p /etc/portage/package.use
printf '%s\n' 'sys-apps/systemd-utils boot kernel-install' 'sys-kernel/installkernel systemd systemd-boot dracut' > /etc/portage/package.use/installkernel
echo 'root=LABEL=gentoo rootflags=subvol=@ rw quiet' > /etc/kernel/cmdline
mkdir -p /etc/cmdline.d
ln -s /etc/kernel/cmdline /etc/cmdline.d/00-installkernel.conf
mkdir -p /etc/dracut.conf.d
printf '%s\n' 'hostonly="yes"' 'add_dracutmodules+=" btrfs "' 'omit_drivers+=" nvidia nvidia_drm nvidia_modeset nvidia_uvm "' > /etc/dracut.conf.d/gentoo.conf
echo gentoo > /etc/kernel/entry-token
dbus-uuidgen --ensure=/etc/machine-id
sha256sum /efi/EFI/systemd/systemd-bootx64.efi | tee /root/sd-boot-before.sha256
emerge --ask --oneshot --changed-use sys-kernel/installkernel sys-apps/systemd-utils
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
- **`entry-token`** fixes the name of Gentoo's boot entries as
  `gentoo-<version>.conf`. Without it they'd be named after the
  machine-id, a long random hash.
- **`machine-id`** is this install's unique ID. `--ensure` creates
  `/etc/machine-id` only if it's missing. It's separate from NixOS's ID.
- **The `sha256sum` line** records a fingerprint of NixOS's bootloader
  binary. Nothing here should replace it. You compare in 4.11 to be sure.
- **The last line** rebuilds installkernel and systemd-utils with the new
  flags. Both are already installed, and Portage doesn't rebuild a package
  just because its flags changed. `--changed-use` says "rebuild if they
  did".

You should see: `cat /etc/kernel/cmdline` printing the line, a hash saved in
`/root/sd-boot-before.sha256`, and the last `emerge` rebuilding the two
packages with `systemd-boot` and `kernel-install` shown as on.

### 4.11 Install the kernel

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

If it prints `FAILED`, Gentoo replaced the loader binary. That's harmless:
it's the same systemd-boot, and it reads every entry. NixOS only puts its
own copy back if that one is newer. Tell me anyway, so we know it happens.

### 4.12 Users, sudo and services

**Runs in: chroot**
```sh
passwd
useradd -m -G wheel,audio,video,input -s /bin/bash Zaion
passwd Zaion
emerge --ask app-admin/sudo net-misc/networkmanager media-video/pipewire media-video/wireplumber
mkdir -p -m 750 /etc/sudoers.d
echo '%wheel ALL=(ALL:ALL) ALL' > /etc/sudoers.d/wheel
chmod 440 /etc/sudoers.d/wheel
grep -q 'includedir /etc/sudoers.d' /etc/sudoers || echo '@includedir /etc/sudoers.d' >> /etc/sudoers
visudo -c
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
- **The sudo rule:** `%wheel ALL=(ALL:ALL) ALL` lets the `wheel` group run
  anything as root. It goes in its own file under `/etc/sudoers.d`, so
  updates to `/etc/sudoers` never clash with it. Gentoo's sudo doesn't
  create that folder or always read it, so the `mkdir` and `grep` lines
  take care of both. `visudo -c` checks every file parses. A broken
  sudoers file locks you out of sudo.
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

### 4.13 Leave the chroot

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

## 5. First boot

From here on, commands labelled **Gentoo (root)** need root: either run
`sudo -i` first, or log in as root on another TTY (Ctrl+Alt+F2).

### 5.1 Boot Gentoo

Reboot. The systemd-boot menu now has a **Gentoo** entry next to the NixOS
ones. Pick it. You'll see OpenRC start each service with a green `[ ok ]`,
then a text login prompt. Log in as `Zaion`.

**Runs in: Gentoo (you)**
```sh
hostname
rc-status
```

`rc-status` shows the services in the current runlevel and whether each
one started.

You should see: `gentoo`, then `elogind`, `dbus` and `NetworkManager` all
`[ started ]`.

**If it doesn't boot:**
- If it stops at a `dracut:/#` emergency shell, the initramfs couldn't find
  the root. Type `reboot`, pick NixOS, and recheck `/etc/kernel/cmdline`
  and fstab through the chroot (3.9).
- To see what's happening, press `e` on the Gentoo entry in the boot menu
  and delete `quiet` for that one boot.
- NixOS is untouched either way.

### 5.2 Wi-Fi

**Runs in: Gentoo (root)**
```sh
nmtui
```

`nmtui` is NetworkManager's text UI. Choose "Activate a connection", pick
your network, and type the password. NetworkManager remembers it.

**Runs in: Gentoo (you)**
```sh
ping -c 3 gentoo.org
```

You should see: three replies and `0% packet loss`.

### 5.3 Sound

**Runs in: Gentoo (you)**
```sh
rc-update --user add pipewire default
rc-update --user add pipewire-pulse default
rc-update --user add wireplumber default
```

These are OpenRC **user services**: they run as you, start when you log in,
and stop when you log out. `pipewire` is the audio server, `pipewire-pulse`
lets apps that only speak PulseAudio use it, and `wireplumber` decides what
plays where. Log out (`exit`) and back in, then:

**Runs in: Gentoo (you)**
```sh
wpctl status
```

You should see: under `Audio` → `Sinks`, your laptop speakers marked with
`*`. If `wpctl` can't connect, user services aren't running on your OpenRC
version. Instead, add `gentoo-pipewire-launcher &` to each compositor's
autostart in the rice project, and run it by hand for now.

### 5.4 Make sure NixOS keeps Gentoo's entry

Reboot into NixOS. A NixOS switch rewrites the boot entries it owns, so
check it leaves Gentoo's alone.

**Runs in: NixOS host (you)**
```sh
nh os switch
ls /boot/loader/entries/ | grep gentoo
```

NixOS's boot builder only deletes entries whose names start with `nixos`,
so this should hold every time. This checks it on your machine.

You should see: the `gentoo-<version>.conf` file still listed.

### 5.5 Keep the ESP tidy after kernel updates

Every new `gentoo-kernel-bin` version is installed **next to** the old one,
and each one puts a kernel and initramfs on the shared 1G ESP. After a world
update that brought a new kernel, boot it once, then:

**Runs in: Gentoo (root)**
```sh
emerge --ask --depclean
ls /efi/loader/entries/
df -h /efi
```

`--depclean` removes packages nothing needs any more, including old kernel
versions. Removing a kernel package also removes its files and entry from
the ESP. Read the list before you say yes. NixOS keeps up to 10 of its own
generations on the same ESP, so keep an eye on `df`.

You should see: one `gentoo-*.conf` per kernel you still want, and the ESP
under about 80% full.

## 6. Graphics and the two compositors

### 6.1 NVIDIA driver

**Runs in: Gentoo (root)**
```sh
echo 'x11-drivers/nvidia-drivers dist-kernel' > /etc/portage/package.use/nvidia
mkdir -p /etc/portage/package.license
echo 'x11-drivers/nvidia-drivers NVIDIA-2025' > /etc/portage/package.license/nvidia
emerge --ask x11-drivers/nvidia-drivers
```

- **`dist-kernel`:** your kernel is Gentoo's prebuilt one (a
  "distribution kernel"). This flag builds the module against it and,
  more importantly, rebuilds the module automatically every time the
  kernel updates. Without it, the first kernel update boots with no
  NVIDIA driver.
- **Open module:** your RTX 5070 is a Blackwell GPU, and Blackwell only
  works with NVIDIA's open kernel module. Current drivers always build the
  open one (the old `kernel-open` flag is gone), so there's nothing to pick.
- **The licence file:** this is the exception promised in 4.2. NVIDIA's
  licence isn't one of the groups you accept globally, so you accept it for
  this one package.
- **Where it runs:** the module builds against the kernel you're running.
  The desktop stays on the Intel GPU; NVIDIA is for games, and the rice
  project sets up offload.

You should see: the driver merged, and after a reboot, `nvidia-smi` printing
the RTX 5070.

### 6.2 Add the GURU overlay

**Runs in: Gentoo (root)**
```sh
emerge --ask app-eselect/eselect-repository dev-vcs/git
eselect repository enable guru
emaint sync -r guru
```

An **overlay** is an extra ebuild repository on top of the main one.
**GURU** is Gentoo's official community overlay: anyone can contribute, and
reviews are lighter than in the main tree. mangowm lives there. Its
`scenefx` library (blur, rounded corners and shadows for wlroots) lives
there too.

You should see: the sync finish, and `ls /var/db/repos/guru/gui-wm` listing
`mangowm`.

### 6.3 Allow testing versions, only for mangowm

**Runs in: Gentoo (root)**
```sh
mkdir -p /etc/portage/package.accept_keywords
printf '%s\n' 'gui-wm/mangowm ~amd64' 'gui-libs/scenefx ~amd64' > /etc/portage/package.accept_keywords/mangowm
mkdir -p /etc/portage/package.mask
echo '>=gui-wm/mangowm-0.19.1' > /etc/portage/package.mask/mangowm
emerge --pretend --verbose gui-wm/mangowm x11-wm/qtile
```

Every ebuild has **keywords**:
- `amd64` means stable on your architecture;
- `~amd64` means "testing" (it works for the maintainer, but hasn't been
  through Gentoo's stability checks).

mangowm and scenefx only have testing versions. These two lines accept
testing for exactly those two packages. Everything else stays stable.
`--pretend` shows what would be installed without doing it. Read the list:

- Both pull in `gui-libs/wlroots` **0.20**. wlroots is **slotted** (shown
  as `:0.20`): if a later version of one of them moves to a newer wlroots,
  both versions install side by side instead of fighting.
- The two packages are called `gui-wm/mangowm` and upstream `mangowm/mango`.
  An older name, `mangowc`, is gone.

**Why the mask:** GURU's checksum for mangowm 0.19.1 no longer matches
the file GitHub serves. Upstream moved the tag after GURU recorded it, so
Portage refuses the download with `Filesize does not match recorded size`.
That's Portage protecting you. 0.19.0 still matches byte for byte, so the
mask holds you on it. When GURU fixes the Manifest (check after an
`emaint sync -r guru` with `emerge --pretend gui-wm/mangowm`), delete
`/etc/portage/package.mask/mangowm` to move up.

You should see: a plan with no red `masked` or `blocked` lines, and
`gui-wm/mangowm-0.19.0` in it. If Portage
asks you to change keywords or USE for something else, stop and ask rather
than accepting its suggestion blindly.

### 6.4 Install them

**Runs in: Gentoo (root)**
```sh
emerge --ask x11-wm/qtile gui-wm/mangowm gui-apps/foot x11-misc/rofi
```

qtile is a tiling window manager written and configured in Python. With
the `wayland` USE flag (global, from 4.2) it also runs as a Wayland
compositor. mangowm is a dwl-based compositor (dwl is a small wlroots
compositor in C) with scenefx effects. foot is a light Wayland terminal,
which both will need. rofi is an app launcher, and mangowm's default
config already has a key for it.

You should see: all four merged, and `which qtile mango foot rofi`
printing four paths.

### 6.5 Make sure they use the Intel GPU

**Runs in: Gentoo (you)**
```sh
ls -l /dev/dri/by-path/
```

Both compositors are built on wlroots, which uses the GPU the firmware
booted on. On a laptop that's normally the Intel one (PCI address
`00:02.0`). The listing shows which `cardN` belongs to which address.

You should see: `pci-0000:00:02.0-card -> ../card1` (or `card0`). Note that
number. If a compositor ever comes up on NVIDIA, start it with
`WLR_DRM_DEVICES=/dev/dri/cardN` in front, using the Intel number. (You
can't give it the `by-path` name, because the colons in it break the
variable.)

### 6.6 Start qtile

**Runs in: Gentoo (you)**
```sh
qtile start -b wayland
```

`-b wayland` picks the Wayland backend. Without a config, qtile uses its
built-in default. The modifier is the Super (Windows) key:

- **Super+Enter** opens a terminal (it finds foot).
- **Super+R** opens a run prompt in the bar.
- **Super+W** closes a window.
- **Super+Tab** cycles layouts.
- **Super+Ctrl+Q** quits back to the TTY.

You should see: a black desktop with qtile's bar at the bottom, and a foot
window on Super+Enter. Quit with Super+Ctrl+Q.

### 6.7 Start mangowm

**Runs in: Gentoo (you)**
```sh
grep -E '^bind=.*(spawn|quit|killclient)' /etc/mango/config.conf
mango
```

With no config of your own, mangowm reads the example it ships,
`/etc/mango/config.conf`. The `grep` prints its launch and quit keys. In
0.19.0 they are:

- **Alt+Enter** opens foot.
- **Alt+Space** opens rofi, the app launcher.
- **Alt+Q** closes a window.
- **Super+M** quits back to the TTY.

If you get stuck inside it, press **Ctrl+Alt+F2**, log in, and run
`pkill mango`. That takes you back to the first TTY.

You should see: mangowm start with an empty desktop, a foot window on
Alt+Enter, and a clean quit back to the TTY on Super+M.

Both compositors run with stock settings. The install is done, and making
them yours is the rice project.

## 7. Give the ESP its space back

The rescue entry was only for the shrink. Turn it off in NixOS.

### 7.1 Disable the rescue entry

In `/etc/nixos/configuration.nix`, next to the other `boot.loader` lines,
add:

```
rice.rescue.enable = false; # rescue entry was for the Gentoo shrink
```

**Runs in: NixOS host (you)**
```sh
nh os switch
ls /boot/rescue
df -h /boot
```

NixOS remembers which extra files it put on the ESP, and removes them once
they're no longer in the config.

You should see: `ls: cannot access '/boot/rescue'`, and about 390M more free
on `/boot` than before. To get the rescue entry back later (say, to resize
again), set it to `true` and switch.

## 8. Later: build your own kernel

Do this once Gentoo has been your playground for a while. It's the classic
Gentoo lesson: you choose exactly what's in the kernel. The prebuilt kernel
stays as the fallback the whole time.

### 8.1 Get the sources

**Runs in: Gentoo (root)**
```sh
emerge --ask sys-kernel/gentoo-sources
eselect kernel list
eselect kernel set linux-<version>-gentoo
ls -l /usr/src/linux
```

`gentoo-sources` is the kernel source with Gentoo's patches. `eselect
kernel` points the `/usr/src/linux` symlink at the version you'll build.
The list also shows `linux-<version>-gentoo-dist`, which is the bin kernel's
own tree. Pick the one **without** `-dist`, by its name.

You should see: `/usr/src/linux -> linux-<version>-gentoo`.

### 8.2 Start from what your machine uses

First use everything once on the bin kernel: Wi-Fi, sound, both
compositors, a USB stick, the webcam. Each one loads its driver module.
Then:

**Runs in: Gentoo (root)**
```sh
cd /usr/src/linux
cp /lib/modules/$(uname -r)/build/.config .config
make olddefconfig
make localmodconfig
make menuconfig
```

A fresh source tree has no config. The `cp` borrows the bin kernel's (its
build tree lives under `/lib/modules/<version>/build`), and `olddefconfig`
fills in defaults for any options that are new in your version.
`localmodconfig` then takes that config and switches off every
module that isn't currently loaded. A 6,000-module distribution kernel
becomes a kernel for **this** laptop. `menuconfig` is the menu where you
can look around and change things. Search with `/`, for example for
`BTRFS_FS` and `NVME`, and check that both are enabled.

You should see: `localmodconfig` finish (answer Enter to any questions to
keep defaults), and the blue menuconfig screen. Save on exit.

### 8.3 Build and install it

**Runs in: Gentoo (root)**
```sh
df -h /efi
make -j12
make modules_install
make install
emerge --ask @module-rebuild
ls /efi/loader/entries/
```

- `make install` calls the same installkernel as the bin kernel did, so you
  get a second Gentoo entry. The ESP check is there again because there are
  now two Gentoo kernels on it. That's the limit: keep at most two.
- `@module-rebuild` rebuilds out-of-tree modules (the NVIDIA driver) for
  the new kernel.

You should see: two `gentoo-*.conf` entries, the bin one and yours.

### 8.4 The fallback rule

Boot your kernel from the menu. Keep `gentoo-kernel-bin` installed until
yours has booted **twice** with everything working. Every time you build a
new version of your own kernel, remove the oldest one of yours, so the ESP
only ever holds the bin kernel and one of yours.

**Runs in: Gentoo (root)**
```sh
uname -r
kernel-install remove <old-version>
```

`uname -r` shows which kernel is running. `kernel-install remove` deletes
an old version's files and boot entry from the ESP.

You should see: the old entry gone from `ls /efi/loader/entries/`.
