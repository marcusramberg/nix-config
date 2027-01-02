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
  imports = [ ./nillkin-pad.nix ];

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
    # The partition behind userdata on the internal storage. The boot image
    # starts it before the microSD card's baldur-root-sd.
    device = "/dev/disk/by-partlabel/baldur-root";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  hardware = {
    firmware = [ firmwareLinks ];
    bluetooth.enable = true;
    keyboard.dual-caps.enable = true;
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

  programs.fjordxy.bundles.artcraft.enable = true;

  programs.springchick = {
    enable = true;
    osk.enable = true;
    settings = {
      main = {
        # 3040x1904 on 8.8 inches.
        dpi = 2.25;
        # Columns on its side, the deck upright. "auto" goes by the panel as
        # mounted, which is upright, and never leaves the deck.
        layout = "hybrid";
        natural_scroll = true;
        lock_on_blank = true;
      };
      xkb = {
        layout = "us,no";
      };
    };
  };

  # Valve's arm64 Steam client; nixpkgs' steam is the x86 one. The kernel uses
  # 4K pages, so it runs on the host with no virtual machine.
  nixpkgs.overlays = [ inputs.steam-arm64-nix.overlays.default ];
  programs.steam-arm64 = {
    enable = true;
    # The kernel is a stub with no configuration for the module to read.
    pageSize = 4096;
    # FEX for x86 games, and for the x86 Proton that Steam gives a Windows
    # game unless Proton (ARM64) is chosen for it.
    hostBinfmt = true;
    # steam-arm64-gamescope: Big Picture inside gamescope, as a window.
    gamescopeSession.enable = true;
  };
  hardware.steam-hardware.enable = true;
  # The x86 Proton looks for the x86 steamclient.so here and stops with an
  # assertion in steam.exe without it. The arm64 client links only its own.
  systemd.user.tmpfiles.rules = [
    "d %h/.steam 0755 - - -"
    "L+ %h/.steam/sdk64 - - - - %h/.local/share/Steam/linux64"
    "L+ %h/.steam/sdk32 - - - - %h/.local/share/Steam/linux32"
  ];

  # Steam and most games are X11 programs, and springchick has no Xwayland.
  # Patched to keep the output's turn from X: Wine passes a turned display
  # on, and a Unity game then sizes its picture for the panel upright, a
  # square with the sides cut off. And to make a window that covers the
  # turned output fullscreen, as one covering an upright output already is,
  # and to size a fullscreen window to the X screen's last pixel: one short
  # and Wine asks to leave fullscreen again (Balatro).
  systemd.packages = [
    (pkgs.xwayland-satellite.overrideAttrs (old: {
      patches = old.patches or [ ] ++ [ ./xwayland-satellite-upright.patch ];
    }))
  ];
  systemd.user.services.xwayland-satellite.wantedBy = [ "graphical-session.target" ];
  environment.sessionVariables.DISPLAY = ":0";

  # fjordxy's login signs in with the disk passphrase the initrd asked for.
  # There is neither here, so every boot would stop at its sign-in screen,
  # which takes a physical keyboard only. greetd signs in once per boot
  # instead; signing out still shows that screen.
  services.greetd.settings.initial_session = {
    inherit (config.fjordxy.login) user;
    command = "${lib.getExe' config.systemd.package "systemd-cat"} --identifier=fjordxy-session ${config.fjordxy.login.session}";
  };

  # springchick's keyboard taps through feedbackd, started from the session
  # bus. Not programs.feedbackd: its udev rules also take the ring and torch
  # LEDs, which tb323fu-linux's helper drives. The user is in input, so the
  # motors need only the mark feedbackd looks for.
  services.dbus.packages = [ pkgs.feedbackd ];
  services.udev.extraRules = ''
    SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="aw86927-haptics", ENV{FEEDBACKD_TYPE}="vibra"
  '';

  # springchick binds the power key itself: short blanks or wakes the panel,
  # long powers off. logind's default powers off on the short press.
  services.logind.settings.Login.HandlePowerKey = "ignore";

  # The boot screen needs the initrd too and never starts.
  systemd.services.plymouth-quit.unitConfig.ConditionPathExists = "/run/plymouth/pid";

  # Don't load secrets we don't need
  profiles.agenix.secrets = [ "nixAccessTokens" ];

  system.stateVersion = "26.11";
}
