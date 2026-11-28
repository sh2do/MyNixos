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
