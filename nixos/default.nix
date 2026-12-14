# Edit this configuration file to define what should be installed on
# your system.  Help is available in the configuration.nix(5) man page
# and in the NixOS manual (accessible by running ‘nixos-help’).

{
  pkgs,
  lib,
  inputs,
  ...
}:
{
  imports = [
    ../modules/agenix.nix
    ../modules/autoupgrade.nix
    ../modules/caddy.nix
    ../modules/fonts.nix
    ../modules/gradient.nix
    ../modules/stoandl.nix
    ../modules/work.nix
    ../modules/nix.nix
    ./amd.nix
    ./boot.nix
    ./ccache.nix
    ./ddcutil.nix
    ./depthcharge.nix
    ./desktop.nix
    ./docker.nix
    ./emacs.nix
    ./gaming.nix
    ./hass.nix
    ./incus.nix
    ./k3s.nix
    ./keyboardmap.nix
    ./kodi.nix
    ./laptop.nix
    ./mediaserver.nix
    ./nvidia.nix
    ./passthrough.nix
    ./pg_upgrade.nix
    ./prometheus.nix
  ];

  age.identityPaths = [ "/home/marcus/.ssh/id_ed25519" ];
  boot.loader.systemd-boot.configurationLimit = lib.mkDefault 5;
  # List packages installed in system profile. To search, run:
  # $ nix search wget
  documentation.man.cache.enable = false;
  environment = {
    etc.hosts.mode = "0644";
    systemPackages = with pkgs; [
      clang-tools
      gcc
      file
      ghostty.terminfo
      gitFull
      inputs.agenix.packages.${pkgs.stdenv.hostPlatform.system}.default
      mosh
      p7zip
      pciutils
      unrar
      usbutils
      wget
    ];
    variables = {
      NIXPKGS_ALLOW_UNFREE = "1";
      SSL_CERT_FILE = "/etc/ssl/certs/ca-bundle.crt";
    };
  };
  networking.firewall = {
    enable = lib.mkDefault true;
    trustedInterfaces = lib.mkDefault [ "tailscale0" ];
    allowedTCPPorts = lib.mkDefault [ 22 ];
    backend = "nftables";
  };
  networking.nftables.enable = true;

  services = {
    fwupd.enable = true;
    tailscale = {
      enable = true;
      extraDaemonFlags = [
        "--no-logs-no-support"
      ];
    };
    timesyncd.enable = lib.mkDefault true;
  };

  programs = {
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };
    fish.enable = true;
    mtr.enable = true;
    nix-ld = {
      enable = true;
      libraries = with pkgs; [
        libgcc.lib
        stdenv.cc.cc
        zlib
        fuse3
        icu
        nss
        openssl
        curl
        expat
        libx11
        vulkan-headers
        vulkan-loader
        vulkan-tools
      ];
    };
    neovim = {
      enable = true;
      viAlias = true;
      defaultEditor = true;
      withRuby = false;
      withPython3 = false;
    };
  };

  users.users.marcus = {
    isNormalUser = true;
    description = "Marcus Ramberg";
    extraGroups = [
      "dialout"
      "docker"
      "feedbackd"
      "i2c"
      "incus-admin"
      "input"
      "libvirtd"
      "networkmanager"
      "pipewire"
      "podman"
      "systemd-journal"
      "tss"
      "uinput"
      "video"
      "wheel"
    ];
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAqWWPb0DqvTwAJKd0Nb/MOdplnTJgxQBSGbJkL2S+nz marcus@butterbee"
    ];
    uid = 1000;
    shell = pkgs.fish;
    initialHashedPassword = lib.mkDefault "$y$j9T$macjSemIfW9l003gAalB5.$1LpRma6WvwC7WwcvkwuwifLrLxcyrOuiKW70/SnC5J0";

  };

  system.systemBuilderCommands = ''
    ln -sv ${pkgs.path} $out/nixpkgs
  '';
  time.timeZone = "Europe/Oslo";
  i18n.defaultLocale = "en_DK.UTF-8";

  nixpkgs.config = {
    allowUnfree = true;
    packageOverrides =
      let
        nixpkgs-small = import inputs.nixpkgs-small {
          inherit (pkgs.stdenv.hostPlatform) system;
          config.allowUnfree = true;
        };
      in
      _: {
        inherit (nixpkgs-small)
          solidcraft
          ;
      };
  };

  nix = {
    nixPath = [ "nixpkgs=/run/current-system/nixpkgs" ];
    distributedBuilds = true;
    gc.randomizedDelaySec = "10m";
  };

  security = {
    # pam.loginLimits = [
    #   {
    #     domain = "marcus";
    #     type = "soft";
    #     item = "nofile";
    #     value = "200000";
    #   }
    # ];
    pki.certificateFiles =
      if builtins.pathExists "/home/marcus/.local/share/mkcert/rootCA.pem" then
        [ /home/marcus/.local/share/mkcert/rootCA.pem ]
      else
        [ ];
    sudo.wheelNeedsPassword = false;
  };
  # Always be sshing
  services.openssh.enable = true;
  nixpkgs.config.permittedInsecurePackages = [
    "electron-39.8.10"
    "jitsi-meet-1.0.8792"
    "minio-2025-10-15T17-29-55Z"
    "olm-3.2.16"
    "pnpm-9.15.9"
  ];
  system.activationScripts.diff = {
    supportsDryActivation = true;
    text = ''
      ${pkgs.nvd}/bin/nvd --nix-bin-dir=${pkgs.nix}/bin diff /run/current-system "$systemConfig"
    '';
  };

}
