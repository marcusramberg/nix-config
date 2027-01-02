{
  inputs,
  pkgs,
  lib,
  options,
  ...
}:
{
  imports = [

    ../../nixos/dmsmobile.nix
    # Temporary: tee-fprintd in place of the libfprint focaltechqsee fprintd.
    inputs.tee-fprintd.nixosModules.default
  ];
  documentation.nixos.enable = false;
  environment = {
    systemPackages = with pkgs; [
      beifahrer # also its polkit action
      hunspell
      hunspellDicts.en-us
      nfc-badge
    ];
  };
  # nfc-badge runs as the user; it needs the door UID and the raw CLF node.
  age.secrets.hackeriet-door.owner = "marcus";
  console.font = "solar24x32";

  vanilla-mobile.device.fairphone5 = {
    enable = true;
    fingerprint.enable = true;
    # Experiment: the stock Android HAL's floors instead of the module's 30/30.
    fingerprint.settings =
      lib.recursiveUpdate options.vanilla-mobile.device.fairphone5.fingerprint.settings.default
        {
          algorithm = {
            min_enrolling_quality_threshold = 40;
            min_enrolling_coverage_threshold = 70;
            min_identify_quality_threshold = 40;
            min_identify_coverage_threshold = 70;
          };
        };
  };
  # dux-shell inhibits sleep for MPRIS itself; this one polls playerctl every second.
  vanilla-mobile.powerManagement.sleepInhibitors.mpris.enable = false;
  # tee-fprintd has no fprintd.service; the fairphone5 DeviceAllow leaves a stub with no ExecStart.
  systemd.services.fprintd.enable = false;
  # Matches the partition labels of the image the phone was flashed with.
  fileSystems = {
    "/" = {
      device = "/dev/disk/by-label/nixos";
      fsType = "ext4";
    };
    "/boot" = {
      device = "/dev/disk/by-label/ESP";
      fsType = "vfat";
    };
  };

  boot.initrd.kernelModules = [ "panel-raydium-rm692e5" ];
  boot.kernelPatches = [
    {
      name = "sched-ext";
      patch = null;
      structuredExtraConfig.SCHED_CLASS_EXT = lib.kernel.yes;
    }
  ];

  hardware = {
    keyboard.dual-caps.enable = true;
    keyboard.dual-caps.swapAlt.enable = true;
  };
  systemd = {
    # beifahrerd, started over D-Bus by the app
    packages = [ pkgs.beifahrer ];
    services.tee-fprintd = {
      after = [ "focal32-load.service" ];
      environment.TEE_FPRINTD_DEBUG = "1";
    };
    # Don't block boot ~9.5s waiting for wifi (ath11k rproc probe defers wlan0 late).
    services.NetworkManager-wait-online.enable = false;
  };

  nix = {
    buildMachines = [
      {
        system = "aarch64-linux";
        sshUser = "marcus";
        hostName = "multron";
        protocol = "ssh-ng";
        supportedFeatures = [
          "kvm"
          "nixos-test"
          "big-parallel"
          "benchmark"
        ];
        maxJobs = 4;
      }
    ];
    settings = {
      max-jobs = 0;
    };
  };
  profiles = {
    agenix.secrets = [
      "nixAccessTokens"
      "hackeriet-door"
    ];
    dmsMobile.enable = true;
    myfonts.enable = true;
  };
  programs.stoandl.enable = true;
  services = {
    dbus.packages = [ pkgs.beifahrer ];
    desktopManager = {
      gnome.enable = true;
    };
    tee-fprintd.enable = true;
    # GNOME brings power-profiles-daemon; vanilla-mobile defaults to TLP.
    tlp.enable = false;
    udev.extraRules = ''
      KERNEL=="st21nfc_raw", GROUP="users", MODE="0660"
    '';
  };
}
