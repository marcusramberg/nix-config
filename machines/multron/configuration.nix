{
  pkgs,
  lib,
  config,
  ...
}:

{
  imports = [
    # Include the results of the hardware scan.
    ../../nixos/llama-swap.nix
    ./hardware-configuration.nix
    ./ane.nix
    ./honeykrisp.nix
  ];

  age.secrets.email-password = {
    # mbsync/msmtp run as the user, so marcus needs to read it.
    # No `marcus` group on NixOS: leave group alone, agenix defaults to the
    # user's primary group. A wrong group here aborts agenix's whole chown step.
    mode = "0400";
    owner = "marcus";
  };

  boot = {
    binfmt.emulatedSystems = [ "x86_64-linux" ];
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = false;
    };
    extraModprobeConfig = ''
      options hid_apple iso_layout=1
      options macsmc_hwmon fan_control=1
    '';
    postBootCommands = ''
      echo 1100 > /sys/class/hwmon/hwmon?/fan1_target
      echo 1100 > /sys/class/hwmon/hwmon?/fan2_target
    '';
  };

  environment.systemPackages = with pkgs; [
    asahi-bless
    asahi-nvram
    asahi-btsync
    asahi-wifisync
    box64
    music-assistant-desktop
    orca-slicer

    # crafts
    diacraft
    filmcraft
    lightcraft
    photocraft
    solidcraft
    vectorcraft
  ];

  fileSystems = {
    "/space" = {
      device = "mspace:/volume1/space";
      fsType = "nfs4";
      options = [
        "nfsvers=4.1"
        "soft"
        "x-systemd.automount"
      ];
    };
    "/homes" = {
      device = "mspace:/volume1/homes";
      fsType = "nfs4";
      options = [
        "nfsvers=4.1"
        "soft"
        "x-systemd.automount"
      ];
    };
  };

  boot.kernelPatches = [
    {
      name = "tools-types-u128";
      patch = ./tools-types-u128.patch;
    }
    {
      # end0 (AQC113): the vendor gate is off in this kernel's config
      name = "aquantia-end0";
      patch = null;
      structuredExtraConfig = with lib.kernel; {
        NET_VENDOR_AQUANTIA = yes;
        AQTION = module;
      };
    }
  ];

  hardware = {
    asahi = {
      extractPeripheralFirmware = true;
      enable = true;
    };
    bluetooth.enable = true;
    keyboard.dual-caps = {
      enable = true;
      # swapAlt = {
      #   enable = true;
      #   devices = [ "/dev/input/by-id/logiwave-event-kbd" ];
      # };
    };
  };

  home-manager.users.marcus = {
    imports = [ ./email.nix ];
  };

  networking = {
    networkmanager.enable = false;
    firewall.allowedTCPPorts = [ 6667 ];
  };

  nix.settings = {
    extra-substituters = [
      "https://nixos-apple-silicon.cachix.org"
    ];
    extra-trusted-public-keys = [
      "nixos-apple-silicon.cachix.org-1:8psDu5SA5dAD7qA0zMy5UT292TxeEPzIz8VVEr2Js20="
    ];
  };
  nixpkgs.config.allowUnsupportedSystem = true;
  # Enable the X11 windowing system.
  profiles = {
    gradientWorker = {
      enable = false;
      id = "01a276a7-66f0-71fc-bfc3-86bc8409e0e6";

    };
    ccache.enable = true;
    dockerHost.enable = true;
    incus.enable = true;
    k3s = {
      enable = false;
      serverAddr = "https://192.168.86.1:6443";
      staticIP = {
        enable = true;
        ip = "192.168.86.21";
      };
    };
  };
  programs = {
    # shared ccache for ARM kernel/device builds (see sandbox-paths above)
    obs-studio = {
      enable = true;
      enableVirtualCamera = true;

    };
    springchick.settings.main.dpi = 1.7;
    streamcontroller.enable = true;
    virt-manager.enable = true;
    wayvnc.enable = true;
  };

  services = {
    ergochat = {
      enable = true;
      settings = {
        logging = [
          {
            level = "debug";
            type = "* -userinput -useroutput";
            method = "stderr";
          }
        ];

      };
    };
    ratbagd.enable = true;

    blueman.enable = true;
    displayManager.sddm.enableHidpi = true;
    libinput.enable = true;
    # ollama = {
    #   enable = true;
    #   package = pkgs.ollama-vulkan;
    #   environmentVariables = {
    #     OLLAMA_CONTEXT_LENGTH = "32400";
    #   };
    # };
    pipewire = {
      enable = true;
      pulse.enable = true;
      extraConfig.pipewire-pulse."context.exec" = [
        {
          path = "pactl";
          args = "load-module module-switch-on-connect";
        }
      ];
      wireplumber.enable = true;
    };
    prometheus.exporters.node.enable = true;
    rustdesk-server = {
      enable = true;
      relay.enable = true;
      signal.relayHosts = [ "mstudio.pig-crested.ts.net" ];
      openFirewall = true;
    };
    xserver = {
      dpi = 140;
    };
    woodpecker-agents.agents = {
      studio = {
        enable = true;
        environment = {
          WOODPECKER_SERVER = "passthrough:///ci-agent.bas.es:443";
          WOODPECKER_GRPC_SECURE = "true";
          WOODPECKER_BACKEND = "docker";
          DOCKER_HOST = "unix:///run/podman/podman.sock";
          WOODPECKER_AGENT_CONFIG_FILE = "/var/lib/woodpecker/agent_config.yaml";
        };
        extraGroups = [ "podman" ];
        environmentFile = [ config.age.secrets.woodpecker-ci.path ];
      };
    };
  };
  systemd = {
    # services."woodpecker-agent-studio".serviceConfig = {
    #   StateDirectory = "woodpecker";
    #   ReadWritePaths = [ "/var/lib/woodpecker" ];
    # };

    network = {
      enable = true;
      wait-online.enable = false;
      # The USB NIC is a fallback link: keep the built-in end0 (which holds the
      # 192.168.86.21 that k3s and incus bind) as the preferred default route.
      # A 30- unit wins over nixos' generic 99-ethernet-default-dhcp for this
      # interface, so it repeats those settings and only raises the metric.
      networks."30-usb-lan" = {
        matchConfig.Name = "enu1u4u3";
        DHCP = "yes";
        networkConfig = {
          IPv6PrivacyExtensions = "kernel";
          MulticastDNS = true;
        };
        dhcpV4Config.RouteMetric = 2000;
        ipv6AcceptRAConfig.RouteMetric = 2000;
      };
    };
  };

  # ollama probes GPUs once at startup; without this it races the asahi
  # driver at boot and stays CPU-only.
  services.udev.extraRules = ''
    SUBSYSTEM=="drm", KERNEL=="renderD128", TAG+="systemd"
  '';
  systemd.services.ollama = {
    wants = [ "dev-dri-renderD128.device" ];
    after = [ "dev-dri-renderD128.device" ];
  };

  # Work around a Linux 7.0 UDP-GSO regression that craters tailscale TX
  # throughput on end0 (outbound bulk transfers collapse to ~150 kB/s while
  # raw TCP / receive stay fast). Disabling UDP segmentation + GSO on the
  # physical NIC restores full speed. See tailscale/tailscale#19777.
  #
  # This is an interim hack. Tailscale ships a proper client-side workaround
  # (keeps UDP GSO, no offload disabling) from v1.99.110 / stable v1.100, and
  # the kernel bug itself is fixed in 7.1.5. mstudio is on tailscale 1.98.2.
  # DROP THIS once any of: tailscale >= 1.100 (or >= 1.99.110), kernel >= 7.1.5,
  # or the two fix commits (torvalds/linux@78effd8, @5f17ae0f595a) are backported.
  systemd.services.fix-end0-udp-gso = {
    description = "Disable broken UDP GSO on end0 (tailscale TX throughput, kernel 7.0 regression)";
    wantedBy = [ "multi-user.target" ];
    after = [ "sys-subsystem-net-devices-end0.device" ];
    bindsTo = [ "sys-subsystem-net-devices-end0.device" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.ethtool}/bin/ethtool -K end0 tx-udp-segmentation off generic-segmentation-offload off";
    };
  };

  # Unlock the top P-core states (3360-3504 MHz), which asahi leaves off by
  # default. Only reachable with a few cores per cluster busy, so it helps
  # lightly threaded work and does nothing for all-core builds.
  # The driver is a module udev loads on its own schedule; loading it via
  # modules-load makes the boost knob exist before the service runs.
  boot.kernelModules = [ "apple_soc_cpufreq" ];
  systemd.services.cpufreq-boost = {
    description = "Enable cpufreq boost states";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = "echo 1 > /sys/devices/system/cpu/cpufreq/boost";
  };

  # Do NOT change this value unless you have manually inspected all the changes it would make to your configuration,
  # and migrated your data accordingly.
  #
  # For more information, see `man configuration.nix` or https://nixos.org/manual/nixos/stable/options#opt-system.stateVersion .
  users.users = {
    arne = {
      description = "Arne";
      isNormalUser = true;
      uid = 1002;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJkHOi39HCigHCOneTKIiY+C809n6d3sNHd3hoy2Uq21"
      ];
    };
    jomar = {
      description = "Jomar";
      isNormalUser = true;
      uid = 1003;
      openssh.authorizedKeys.keys = [
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIPkWRFjzmUk/FJR1g3Ck5jRmRUctAeS/remDgAWZPFWP jomarj@gmail.com"
      ];
    };
    marcus = {
      # Needed for the mbsync systemd user timer to run without a login session.
      linger = true;
    };
  };
  virtualisation = {
    libvirtd.enable = true;
    waydroid.enable = true;
  };
  zramSwap.enable = true;
}
