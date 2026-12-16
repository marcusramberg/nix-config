# boot.loader.depthcharge — boot NixOS from depthcharge, the ChromeOS bootloader.
#
# Depthcharge has no boot menu and reads nothing from a filesystem: it loads a
# single FIT image (kernel + initrd + dtb), wrapped in a vboot header, straight
# out of a raw GPT partition of type "ChromeOS kernel". So there are no boot
# entries to manage here. Each activation repacks that image for the system
# being installed and writes it over a partition.
#
# Nothing here is specific to a board: pick the dtbs, point it at the kernel
# partitions, and it works on any depthcharge machine. Written so it could go
# upstream; keep it that way.
#
# Consequences worth knowing before relying on this:
#
#   * `nixos-rebuild switch` replaces the kernel depthcharge boots. Userspace
#     generations still roll back normally, but the kernel does not, unless you
#     give `partitions` two or more slots -- then activations alternate between
#     them and depthcharge falls back to the previous slot when the new one
#     fails to mark itself as booted. With a single slot a bad kernel means a
#     recovery USB.
#   * The image is signed with the public vboot developer keys, which is what
#     every depthcharge machine in developer mode accepts. It is not a secret
#     and buys no integrity; set `keydir` if you have enrolled your own keys.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.boot.loader.depthcharge;

  # Cross-packing is fine -- mkdepthcharge only ever compresses and signs, it
  # never runs the target kernel -- so these can come from buildPackages and the
  # image can be built anywhere. Note that the installer below still needs them
  # at runtime on the target, which is why it takes them from pkgs.
  inherit (pkgs) depthcharge-tools vboot_reference;

  # Everything the image needs is already laid out in a system's toplevel:
  # kernel, initrd, init, kernel-params and dtbs. Reading it from there at
  # install time rather than closing over it at eval time is what keeps
  # installBootLoader out of a cycle with system.build.toplevel.
  packImage = ''
    pack_image() {
      local toplevel="$1" output="$2"
      local cmdline dtbs=()

      cmdline="init=$toplevel/init $(cat "$toplevel/kernel-params")"

      ${lib.concatMapStringsSep "\n      " (dtb: ''
        if [ ! -e "$toplevel/dtbs/${dtb}" ]; then
          echo "depthcharge: $toplevel/dtbs/${dtb} does not exist." >&2
          echo "depthcharge: check boot.loader.depthcharge.dtbs against your kernel." >&2
          exit 1
        fi
        dtbs+=("$toplevel/dtbs/${dtb}")
      '') cfg.dtbs}

      mkdepthcharge \
        --output "$output" \
        --arch ${pkgs.stdenv.hostPlatform.linuxArch} \
        --format fit \
        --compress ${cfg.compression} \
        --name "NixOS" \
        --keydir ${cfg.keydir} \
        --cmdline "$cmdline" \
        --vmlinuz "$toplevel/kernel" \
        --initramfs "$toplevel/initrd" \
        ${lib.optionalString (cfg.dtbs != [ ]) ''--dtbs "''${dtbs[@]}"''}
    }
  '';

  installer = pkgs.writeShellApplication {
    name = "install-depthcharge";
    runtimeInputs = [
      depthcharge-tools
      vboot_reference # cgpt, futility
      pkgs.util-linux # lsblk, blockdev
      pkgs.coreutils
    ];
    text = ''
      toplevel="$1"
      slots=(${lib.escapeShellArgs cfg.partitions})

      ${packImage}

      tmp=$(mktemp -d)
      trap 'rm -rf "$tmp"' EXIT
      pack_image "$toplevel" "$tmp/image.kpart"

      # cgpt works on a whole disk plus a partition index, so map each slot back
      # to those. Resolve symlinks first: /dev/disk/by-* is the sane way to name
      # a slot, but lsblk wants the real node.
      declare -a disks indices
      imagesize=$(stat -c %s "$tmp/image.kpart")
      for slot in "''${slots[@]}"; do
        node=$(readlink -f "$slot")
        if [ ! -b "$node" ]; then
          echo "depthcharge: $slot is not a block device" >&2
          exit 1
        fi
        disks+=("/dev/$(lsblk -no PKNAME "$node" | head -1)")
        indices+=("$(lsblk -no PARTN "$node" | head -1)")

        size=$(blockdev --getsize64 "$node")
        if [ "$imagesize" -gt "$size" ]; then
          echo "depthcharge: image is $imagesize bytes, $slot holds only $size." >&2
          echo "depthcharge: shrink the initrd or enlarge the kernel partition." >&2
          exit 1
        fi
      done

      # Never write the slot we booted from; depthcharge fills in kern_guid=%U
      # with the partition it loaded. Lowest priority alone is not enough,
      # because after an activation the written slot is priority 2 and the other
      # priority 1, so a second activation before a reboot would pick the
      # running one. Besides replacing the kernel under a live system, that
      # leaves depthcharge-bless blessing a kernel that never booted, which
      # removes the fallback entirely.
      booted_guid=""
      if [ -r /proc/cmdline ]; then
        read -r cmdline < /proc/cmdline
        if [[ $cmdline =~ (^|[[:space:]])kern_guid=([^[:space:]]+) ]]; then
          booted_guid=$(echo "''${BASH_REMATCH[2]}" | tr '[:upper:]' '[:lower:]')
        fi
      fi

      target=""
      lowest=""
      for i in "''${!slots[@]}"; do
        if [ "''${#slots[@]}" -gt 1 ] && [ -n "$booted_guid" ]; then
          uuid=$(cgpt show -i "''${indices[$i]}" -u "''${disks[$i]}" | tr '[:upper:]' '[:lower:]')
          if [ "$uuid" = "$booted_guid" ]; then
            continue
          fi
        fi
        prio=$(cgpt show -i "''${indices[$i]}" -P "''${disks[$i]}")
        if [ -z "$lowest" ] || [ "$prio" -lt "$lowest" ]; then
          lowest="$prio"
          target="$i"
        fi
      done

      # Only reachable with a single slot, which the loop does not skip:
      # writing the running slot is the documented single-slot tradeoff.
      if [ -z "$target" ]; then
        target=0
      fi

      echo "depthcharge: writing ''${slots[$target]}"
      dd if="$tmp/image.kpart" of="''${slots[$target]}" bs=4M conv=fsync status=none

      if [ "''${#slots[@]}" -gt 1 ]; then
        # Highest priority, but unproven: depthcharge spends the one try on it
        # and drops back to the other slot unless depthcharge-bless marks it good.
        cgpt add -i "''${indices[$target]}" -P 2 -T 1 -S 0 "''${disks[$target]}"
        for i in "''${!slots[@]}"; do
          if [ "$i" -ne "$target" ]; then
            cgpt add -i "''${indices[$i]}" -P 1 "''${disks[$i]}"
          fi
        done
      else
        cgpt add -i "''${indices[$target]}" -P 2 -T 0 -S 1 "''${disks[$target]}"
      fi
    '';
  };
in
{
  options.boot.loader.depthcharge = {
    enable = lib.mkEnableOption "the depthcharge ChromeOS bootloader";

    partitions = lib.mkOption {
      type = lib.types.nonEmptyListOf lib.types.str;
      example = [
        "/dev/disk/by-partlabel/KERN-A"
        "/dev/disk/by-partlabel/KERN-B"
      ];
      description = ''
        Partitions of GPT type "ChromeOS kernel" to install boot images into,
        each at least as large as the compressed kernel and initrd together.

        Give two or more to get A/B kernel rollback: each activation writes the
        lowest-priority slot and hands it a single boot attempt, so a kernel that
        never reaches `multi-user.target` falls back to its predecessor. With one
        slot there is no fallback.

        Name them under {file}`/dev/disk/by-partlabel` or `by-partuuid` rather
        than {file}`/dev/sdX`, which moves around.
      '';
    };

    dtbs = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "qcom/sc7180-trogdor-homestar-r4.dtb" ];
      description = ''
        Device trees to pack into the image, as paths under the system's
        {file}`dtbs` directory. Depthcharge picks the one matching the board, so
        listing several revisions of the same machine is fine and costs only
        image size. Leave empty on machines that boot without a device tree.
      '';
    };

    compression = lib.mkOption {
      type = lib.types.enum [
        "none"
        "lz4"
        "lzma"
      ];
      default = "lzma";
      description = ''
        How to compress the kernel inside the image. Not every board's
        depthcharge can decompress every format; `lzma` and `lz4` are widely but
        not universally supported, and `none` always works at the cost of size.
        {command}`depthchargectl config boots-lzma-kernel` answers this for the
        running board.
      '';
    };

    keydir = lib.mkOption {
      type = lib.types.path;
      default = "${vboot_reference}/share/vboot/devkeys";
      defaultText = lib.literalExpression ''"''${pkgs.vboot_reference}/share/vboot/devkeys"'';
      description = ''
        Directory holding the `kernel.keyblock` and `kernel_data_key.vbprivk`
        used to sign the image. The default is the public vboot developer keys,
        which every depthcharge machine in developer mode accepts. Override this
        only if you have enrolled your own keys in firmware.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.hardware.deviceTree.enable -> cfg.dtbs != [ ];
        message = "boot.loader.depthcharge.dtbs is empty, but this system builds device trees.";
      }
    ];

    # grub.enable defaults to true, so take it out of the way as the other
    # loaders do.
    boot.loader.grub.enable = lib.mkDefault false;

    system.build = {
      installBootLoader = lib.getExe installer;

      # The same image the installer would write, but built rather than packed
      # on the target. Nothing in the system closure refers to this, so it does
      # not pull installBootLoader into a cycle -- it exists to bootstrap a
      # machine that cannot yet run its own activation script:
      #
      #   nix build .#nixosConfigurations.<host>.config.system.build.depthchargeImage
      #   dd if=result of=/dev/disk/by-partlabel/KERN-A
      # Packed on the build platform, not the target: mkdepthcharge only
      # compresses and signs, so this needs no emulation.
      depthchargeImage =
        pkgs.buildPackages.runCommand "depthcharge-${config.system.nixos.label}.kpart"
          {
            nativeBuildInputs = [
              pkgs.buildPackages.depthcharge-tools
              pkgs.buildPackages.vboot_reference
            ];
          }
          ''
            ${packImage}
            pack_image ${config.system.build.toplevel} $out
          '';
    };

    # Tell depthcharge the slot we booted actually works. Until this runs the
    # slot still has a try pending, so a kernel that panics before reaching
    # multi-user boots the other slot next time. Ordered late on purpose: being
    # able to get to a login is the thing being attested.
    systemd.services.depthcharge-bless = lib.mkIf (lib.length cfg.partitions > 1) {
      description = "Mark the booted depthcharge kernel slot as good";
      wantedBy = [ "multi-user.target" ];
      after = [ "multi-user.target" ];
      # Bless once per boot. The unit's text changes whenever its inputs do, a
      # nixpkgs bump being enough, and switch-to-configuration restarts changed
      # oneshots. Running it after an activation has rewritten a slot would
      # bless a kernel that never booted, since kern_guid still names the slot
      # this system started from rather than what is in it now.
      restartIfChanged = false;
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      path = [
        vboot_reference
        pkgs.util-linux
        pkgs.coreutils
        pkgs.gnused
      ];
      script = ''
        # depthcharge fills in kern_guid=%U with the partition it booted.
        guid=$(tr ' ' '\n' < /proc/cmdline | sed -n 's/^kern_guid=//p' | tr '[:upper:]' '[:lower:]')
        if [ -z "$guid" ]; then
          echo "no kern_guid on the command line; not booted by depthcharge?" >&2
          exit 0
        fi

        node=$(readlink -f "/dev/disk/by-partuuid/$guid")
        disk="/dev/$(lsblk -no PKNAME "$node" | head -1)"
        index=$(lsblk -no PARTN "$node" | head -1)

        cgpt add -i "$index" -S 1 -T 0 -P 2 "$disk"
        echo "blessed $node (partition $index on $disk)"
      '';
    };

    environment.systemPackages = [
      depthcharge-tools
      vboot_reference
    ];
  };
}
