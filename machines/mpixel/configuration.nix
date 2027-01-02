{
  pkgs,
  lib,
  inputs,
  ...
}:
{
  imports = [

    ../../nixos/dmsmobile.nix
    inputs.tee-fprintd.nixosModules.default
  ];

  boot.kernelParams = [ "exynos_gsa.gsc_version=1" ];
  boot.loader.systemd-boot.configurationLimit = lib.mkForce 5;
  documentation.nixos.enable = false;
  environment = {
    sessionVariables.WLR_RENDER_DRM_DEVICE = "/dev/dri/by-path/platform-1f000000.gpu-render"; # panthor, stable across probe order
    systemPackages = with pkgs; [
      hunspell
      hunspellDicts.en-us
      tastiera
    ];
  };

  hardware = {
    bluetooth.enable = true;
    keyboard.dual-caps.enable = true;
    keyboard.dual-caps.swapAlt.enable = true;
    pixel9pro = {
      audio.enable = true;
      bluetooth.enable = true;
      display.enable = true;
      fingerprint.enable = true;
      haptics.enable = true;
      modem = {
        enable = true;
        modemManager = true;
      };
      # For the suspend hang: /sys/power/pm_test and pm_print_times. Drop again after.
      powerDebug.enable = true;
      sensors.enable = true;
      wifi.enable = true;
    };
    sensor.iio.enable = true;

  };

  # No gsm.device-id: MM's id for the modem is not stable. Without an APN MM dials telenor.smart (cause 33).
  networking.networkmanager.ensureProfiles.profiles.mobile = {
    connection = {
      id = "mobile";
      type = "gsm";
      autoconnect = true;
    };
    gsm.apn = "internet";
    gsm.home-only = true;
    ipv4.method = "auto";
    ipv6.method = "auto";
  };

  # Don't block boot ~9.5s waiting for wifi (ath11k rproc probe defers wlan0 late).
  systemd.services.NetworkManager-wait-online.enable = false;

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
    dmsMobile.enable = true;
    myfonts.enable = true;
  };
  services = {
    desktopManager = {
      gnome.enable = true;
    };
    tee-fprintd.enable = true;
  };
  profiles.agenix.secrets = [ "nixAccessTokens" ];
}
