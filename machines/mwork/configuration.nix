{
  pkgs,
  lib,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ./hardware-configuration.nix
    ./sound.nix
    ../../nixos/rex.nix
    ../../modules/pipewire.nix
  ];

  boot = {
    # Use latest kernel.
    kernelPackages = pkgs.linuxPackages_latest;

    initrd.luks.devices."luks-9de8d567-1ec4-4d2f-896b-a0f6711d4d44".device =
      "/dev/disk/by-uuid/9de8d567-1ec4-4d2f-896b-a0f6711d4d44";
  };
  environment.systemPackages = with pkgs; [
    plexamp
    spotify
    ssh-tpm-agent
    swaylock
  ];

  hardware = {
    bluetooth = {
      enable = true;
      powerOnBoot = true;
    };
    keyboard.dual-caps = {
      enable = true;
      swapAlt = {
        enable = true;
        devices = [
          "/dev/input/by-path/platform-i8042-serio-0-event-kbd"
          "/dev/input/by-id/usb-Logitech_USB_Receiver-event-kbd"
          "/dev/input/by-id/usb-SDINNOVATION_Gaming_Keyboard_003123456789-event-kbd"
        ];
      };
    };
  };
  programs.appimage = {
    enable = true;
    binfmt = true;
    package = pkgs.appimage-run.override {
      extraPkgs = pkgs: [
        pkgs.libglvnd
        pkgs.mesa
      ];
    };
  };
  # swaylock stays the locker, so fjordxy's own lock screen stands down.
  fjordxy.login.lock.enable = false;
  programs.springchick.settings = {
    main = {
      dpi = 1.1;
      # swaylock answers every lock (logind, the key below), not sc-bar's
      # PIN-only lock screen.
      locker = "swaylock -f";
    };
    # Builds run in terminals that are out of view; the background tier's
    # 30% of a core is a phone's battery saving.
    resources.apps.foot = "ignore";
    keybinds.binding = [
      {
        key = "l";
        mods = [
          "Ctrl"
          "Super"
        ];
        action = "lock";
      }
    ];
  };

  # Friendlier audio device names (dock + RØDE are specific to this laptop).

  # Install the driver
  services = {
    fprintd.enable = true;
    resolved = {
      enable = true;
      settings.Resolve = {
        MulticastDNS = false;
      };

    };
    xserver.xkb.variant = lib.mkForce "mac-iso";
  };
  security.pam.services = {
    greetd.fprintAuth = false;
    login.unixAuth = true;
    login.fprintAuth = false;
    kwallet.fprintAuth = true;
    # Password, not a fingerprint wait, when unlocking.
    swaylock.fprintAuth = false;
  };

  # Enable networking
  networking = {
    networkmanager = {
      appendNameservers = [ "1.1.1.1" ];
      dns = "systemd-resolved";
      enable = true;
      plugins = lib.mkForce [ ];
      wifi.backend = "iwd";
    };
  };
  networking.firewall.enable = false;

  profiles = {
    doom.enable = true;
    incus.enable = true;
    limine = {
      enable = true;
      secureboot = true;
    };
    work.enable = true;
  };
  services = {
    knot.enable = true;
    udev.extraRules = ''
      # DFU (Internal bootloader for STM32 and AT32 MCUs)
      SUBSYSTEM=="usb", ATTRS{idVendor}=="2e3c", ATTRS{idProduct}=="df11", MODE="0664", GROUP="dialout"
      SUBSYSTEM=="usb", ATTRS{idVendor}=="0483", ATTRS{idProduct}=="df11", MODE="0664", GROUP="dialout"

      SUBSYSTEM=="usb",  ATTRS{idVendor}=="0416", ATTRS{idProduct}=="5020", MODE="0666"
      # FIXME: the following line is not sufficient for pyhidapi.
      KERNEL=="hidraw*", ATTRS{idVendor}=="0416", ATTRS{idProduct}=="5020", ATTRS{busnum}=="1", MODE="0666"

      # power management for  x1 fprint sensor
      ACTION=="add", SUBSYSTEM=="usb", ATTR{idVendor}=="06cb", ATTR{idProduct}=="00fc", TEST=="power/control", ATTR{power/control}="on"
      # xreal one
      KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0666"
      SUBSYSTEM=="usb", ATTR{idVendor}=="3318", MODE="0666"
      KERNEL=="hidraw*", SUBSYSTEM=="hidraw", MODE="0660", GROUP="users", TAG+="uaccess", TAG+="udev-acl"
    '';
  };
  systemd.sleep.settings.Sleep = {
    AllowHibernation = false;
    AllowHybridSleep = false;
    AllowSuspendThenHibernate = false;
  };
  virtualisation = {
    docker.enable = true;
    waydroid.enable = true;
    podman.enable = true;
  };
}
