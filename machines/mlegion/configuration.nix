# mlegion — Lenovo Legion Tab Gen 5 (TB323FU, Snapdragon 8 Elite Gen 5).
#
# Boots through tb323fu-linux's boot image in boot_a: its kernel and initramfs
# mount the root and start NixOS stage 2 from the newest system generation, so
# there is no NixOS kernel, initrd or bootloader here. Android stays in boot_b
# as the way back.
#
# This is the boot part of tb323fu-linux's rootfs/nixos/configuration.nix. That
# module also sets locale, networking and a desktop, which nixos/ does here.
#
# First install: tb323fu-linux's installer with install-module.sh from this
# directory, which copies a built system onto the card.
#
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  tb323fu = inputs.tb323fu-linux;
  # A stub: the boot image carries the modules of its own kernel and the
  # initramfs mounts them on /lib/modules/<release>, so a kernel update is a
  # new boot image and no rebuild. boot.extraModulePackages cannot work.
  kernel = pkgs.callPackage "${tb323fu}/packaging/nix/prebuilt-kernel.nix" {
    # Without it every CONFIG_ reads as unset and modules that assert one fail.
    configfile = "${tb323fu}/kernel/config/reference.config";
    # callPackage would fill this with pkgs.kernelPatches, an attribute set.
    kernelPatches = [ ];
  };
  # The firmware is the tablet's own, copied off its Android /vendor into
  # /lib/firmware on the root when it is installed. It may not be passed on, so
  # it stays out of this repository and out of the store. These links put it
  # where tb323fu-linux's units look (/run/current-system/firmware); the kernel
  # finds /lib/firmware by itself. Without it there is no touch, Wi-Fi,
  # Bluetooth, GPU or sound.
  firmwareLinks = pkgs.runCommand "mlegion-firmware-links" { } ''
    mkdir -p $out/lib/firmware
    for f in qcom ath12k qca novatek aw882xx_acf.bin; do
      ln -s /lib/firmware/$f $out/lib/firmware/$f
    done
  '';
in
{
  boot = {
    initrd.enable = false;
    kernelPackages = pkgs.linuxPackagesFor kernel;
    loader = {
      grub.enable = false;
      external = {
        enable = true;
        installHook = pkgs.writeShellScript "mlegion-install-bootloader" ''
          echo "the boot image's initramfs starts /nix/var/nix/profiles/system/init; nothing to install"
        '';
      };
    };
  };

  fileSystems."/" = {
    # The installer's name for the root partition on the microSD card.
    device = "/dev/disk/by-partlabel/baldur-root-sd";
    fsType = "ext4";
    options = [
      "noatime"
      # The image is written into a larger partition.
      "x-systemd.growfs"
    ];
  };

  hardware = {
    firmware = [ firmwareLinks ];
    bluetooth.enable = true;
  };

  networking = {
    networkmanager = {
      enable = true;
      unmanaged = [ "interface-name:usb0" ];
    };
    # No cellular on this tablet, and nothing may start the modem: its
    # watchdog resets the whole SoC. For the same reason there is no rmtfs.
    modemmanager.enable = false;
  };

  # The boot image's initramfs sets up a USB gadget with a network interface
  # and a serial port. A fixed address (the other end takes 192.168.7.1/24) and
  # a login on the port keep the tablet reachable over the cable when Wi-Fi or
  # the screen is not.
  systemd.network.networks."50-usb0" = {
    matchConfig.Name = "usb0";
    address = [ "192.168.7.2/24" ];
    linkConfig.RequiredForOnline = "no";
  };
  systemd.services."serial-getty@ttyGS0" = {
    overrideStrategy = "asDropin";
    wantedBy = [ "getty.target" ];
  };

  services.tb323fu = {
    enable = true;
    # Rotation and light come from the sensor hub on the ADSP, which asks for
    # its libraries, configs and this tablet's factory calibration over
    # fastrpc. tb323fu-sensors-tree copies them off the Android partitions on
    # first start. A string, so they stay out of the store like the firmware.
    sensors.dataDir = "/var/lib/tb323fu/sensors";
  };
  # tb323fu-linux gives only the units it starts itself their tools.
  systemd.services.tb323fu-sensors-tree.path = [
    pkgs.coreutils
    pkgs.util-linux
  ];

  # The modules are on the initramfs' /lib/modules mount, not in the
  # generation where NixOS's condition looks.
  systemd.services.kmod-static-nodes.unitConfig.ConditionFileNotEmpty = lib.mkForce [
    ""
    "/lib/modules/%v/modules.devname"
  ];

  # springchick's own sc-lock has an on-screen keyboard; fjordxy's lock screen
  # takes a physical one only, so it stands down rather than taking
  # `[main] locker`.
  fjordxy.login.lock.enable = false;

  programs.springchick = {
    enable = true;
    osk.enable = true;
    settings = {
      main = {
        # 3040x1904 on 8.8 inches.
        dpi = 2.25;
        layout = lib.mkDefault "auto";
        natural_scroll = true;
        lock_on_blank = true;
      };
      xkb = {
        layout = "us,no";
      };
    };
  };

  # fjordxy's login signs in with the disk passphrase the initrd asked for.
  # There is neither here, so every boot would stop at its sign-in screen,
  # which takes a physical keyboard only. greetd signs in once per boot
  # instead; signing out still shows that screen.
  services.greetd.settings.initial_session = {
    inherit (config.fjordxy.login) user;
    command = "${lib.getExe' config.systemd.package "systemd-cat"} --identifier=fjordxy-session ${config.fjordxy.login.session}";
  };

  # springchick binds the power key itself: short blanks or wakes the panel,
  # long powers off. logind's default powers off on the short press.
  services.logind.settings.Login.HandlePowerKey = "ignore";

  # The boot screen needs the initrd too and never starts.
  systemd.services.plymouth-quit.unitConfig.ConditionPathExists = "/run/plymouth/pid";

  # Don't load secrets we don't need
  profiles.agenix.secrets = [ "nixAccessTokens" ];

  system.stateVersion = "26.11";
}
