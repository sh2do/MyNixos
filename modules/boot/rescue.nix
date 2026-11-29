# "NixOS rescue (RAM)": a whole NixOS live system (the netboot-minimal image)
# on the ESP as one more systemd-boot entry. It loads into memory, so the NVMe
# isn't mounted and the ext4 root can be shrunk offline for the Gentoo
# partition, with no USB stick. Steps: docs/GENTOO-INSTALL.md, chapter 2.
#
# Turn it off once the shrink is done (it takes ~400M of the 1G ESP):
#   rice.rescue.enable = false;
{ config, lib, pkgs, inputs, ... }:

let
  rescue = inputs.nixpkgs.lib.nixosSystem {
    system = "x86_64-linux";
    modules = [
      "${inputs.nixpkgs}/nixos/modules/installer/netboot/netboot-minimal.nix"
      ({ lib, pkgs, ... }: {
        system.stateVersion = lib.trivial.release; # a live image, no state to keep
        # Fit the ESP: no nixpkgs copy (channel + flake registry pin it, ~200M),
        # no ZFS, CIFS or XFS (all pull in Python), no docs, xz over zstd. Nothing
        # here installs NixOS.
        system.installer.channel.enable = false;
        nixpkgs.flake.setFlakeRegistry = false;
        nixpkgs.flake.setNixPath = false;
        boot.supportedFilesystems.zfs = lib.mkForce false;
        boot.supportedFilesystems.cifs = lib.mkForce false;
        boot.supportedFilesystems.xfs = lib.mkForce false; # xfs_scrub: Python again
        netboot.squashfsCompression = "xz -Xdict-size 100% -Xbcj x86";
        system.disableInstallerTools = true; # nixos-rebuild also pulls in Python
        # Offline by design: the guide is read from the phone.
        networking.networkmanager.enable = lib.mkForce false;
        networking.wireless.enable = lib.mkForce false;
        documentation.enable = false;
        # What the shrink and the new partition need.
        environment.systemPackages = with pkgs; [ parted e2fsprogs btrfs-progs gptfdisk ];
      })
    ];
  };
  build = rescue.config.system.build;
in
{
  options.rice.rescue.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = "The RAM-only NixOS rescue entry in systemd-boot.";
  };

  config = lib.mkIf config.rice.rescue.enable {
    boot.loader.systemd-boot.extraFiles = {
      "rescue/bzImage" = "${build.kernel}/bzImage";
      "rescue/initrd" = "${build.netbootRamdisk}/initrd";
    };
    # Same command line as the image's own netboot.ipxe. The sort key lists it
    # last, so it's never the default.
    boot.loader.systemd-boot.extraEntries."rescue.conf" = ''
      title NixOS rescue (RAM)
      sort-key z-rescue
      linux /rescue/bzImage
      initrd /rescue/initrd
      options init=${build.toplevel}/init ${toString rescue.config.boot.kernelParams}
    '';
  };
}
