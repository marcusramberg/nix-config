{
  description = "nix.means.no";

  outputs =
    { self, ... }@args:
    let
      # inputs are pinned with tack: .tack/pins.toml, `tack update`
      pins = removeAttrs ((import ./.tack) { flakeInputs = args; }) [
        "__functor"
        "_meta"
        "_patched"
      ];
      inputs = pins // {
        inherit self;
      };
      inherit (inputs) flake-parts hei;
      inherit (import ./lib { inherit inputs; }) mkNixHost mkDesktopHost mkHMConfig;
    in
    flake-parts.lib.mkFlake
      {
        inherit inputs;
        # flake-parts (inputs') and clan read self.inputs, which is empty with tack
        self = self // {
          inputs = pins;
        };
      }
      (_: {
        imports = [
          inputs.home-manager.flakeModules.home-manager
          inputs.clan-core.flakeModules.default
        ];
        clan = {
          # Clan wide settings. (Required)
          meta.name = "means_no";
          inventory.instances = {
            clan-cache = {
              module = {
                name = "trusted-nix-caches";
                input = "clan-core";
              };
            };
          };
          machines = {
            multron = mkDesktopHost "multron" {
              extraModules = [
                inputs.apple-silicon-support.nixosModules.apple-silicon-support
              ];
              system = "aarch64-linux";
              shell = "fjordxy";
            };
            mhub = mkNixHost "mhub" { };
            mbox = mkNixHost "mbox" {
              extraModules = [ inputs.jovian.nixosModules.default ];
            };
            mwork = mkDesktopHost "mwork" { shell = "fjordxy"; };
            mdesk = mkDesktopHost "mdesk" { };
            mtop = mkDesktopHost "mtop" { shell = "fjordxy"; };
            mbench = mkNixHost "mbench" {
            };
            mdeck = mkNixHost "mdeck" {
              extraModules = [
                inputs.jovian.nixosModules.default
                inputs.springchick.nixosModules.springchick
              ];
            };
            mgrate = mkDesktopHost "mgrate" { };
            mwall = mkNixHost "mwall" {
              system = "aarch64-linux";
              extraModules = [ inputs.nixos-bpi-r4-pro.nixosModules.default ];
            };
            mlab = mkDesktopHost "mlab" { };
            mrack01 = mkNixHost "mrack01" { };
            mvirt = mkNixHost "mvirt" { };
            mchrome = mkDesktopHost "mchrome" {
              system = "aarch64-linux";
              shell = "fjordxy";
            };
            mlegion = mkDesktopHost "mlegion" {
              system = "aarch64-linux";
              shell = "fjordxy";
              extraModules = [
                inputs.tb323fu-linux.nixosModules.default
                inputs.steam-arm64-nix.nixosModules.default
              ];
            };
            mpixel = mkNixHost "mpixel" {
              system = "aarch64-linux";
              extraModules = [
                inputs.springchick.nixosModules.springchick
                inputs.nixos-pixel-9pro.nixosModules.default
              ];
            };
            dmsmobile = mkNixHost "dmsmobile" {
              system = "aarch64-linux";
              extraModules = [
                inputs.springchick.nixosModules.springchick
                inputs.vanilla-mobile-nixos.nixosModules.vanilla-mobile
              ];
            };
            mfajita = mkNixHost "mfajita" {
              system = "aarch64-linux";
              extraModules = [
                inputs.springchick.nixosModules.springchick
                inputs.vanilla-mobile-nixos.nixosModules.vanilla-mobile
              ];
            };
          };
          specialArgs = { inherit inputs self; };
        };
        flake = {
          installers = builtins.mapAttrs (
            _: config:
            (inputs.unattended-installer.lib.diskoInstallerWrapper config { }).config.system.build.isoImage
          ) self.nixosConfigurations;

          homeConfigurations = {
            marcus = mkHMConfig { };
            aarch64 = mkHMConfig { system = "aarch64-linux"; };
          };
        };
        perSystem =
          { pkgs, system, ... }:
          {
            apps.default = {
              type = "app";
              program = "${hei.packages.${system}.default}/bin/hei";
            };
            devShells = {
              default = pkgs.mkShellNoCC {
                # nix flake show/check ignore allow-import-from-derivation from nix.conf
                NIX_CONFIG = ''
                  experimental-features = nix-command flakes
                  allow-import-from-derivation = true
                '';
                packages = with pkgs; [
                  attic-client
                  git
                  go-task
                  (inputs.clan-core.packages.${system}.clan-cli.override { nix = pkgs.nixVersions.latest; })
                  inputs.hei.packages.${system}.default
                  inputs.tack.packages.${system}.default
                  lolcat
                  home-manager
                  neovim
                ];
                shellHook = ''
                  ${self.checks.${system}.pre-commit-check.shellHook}
                  head -n 7 README.md|tail -n4|lolcat
                '';
              };
              update = pkgs.mkShellNoCC {
                NIX_CONFIG = "experimental-features = nix-command flakes";
                packages = with pkgs; [
                  attic-client
                  inputs.nix-fast-build.packages.${system}.default
                ];
              };
            };
            packages = {
              voyager = pkgs.callPackage ./packages/voyager { };
              riff-client = pkgs.callPackage ./packages/riff-client { };
            };
            checks = {
              home-manager =
                self.homeConfigurations.${
                  if system == "x86_64-linux" then "marcus" else "aarch64"
                }.activationPackage;
              pre-commit-check = inputs.pre-commit-hooks.lib.${system}.run {
                src = ./.;
                hooks = {
                  nixfmt.enable = true;
                  deadnix.enable = true;
                  statix = {
                    enable = true;
                    # generated tack resolver
                    settings.ignore = [ ".tack" ];
                  };
                };
              };
            };
          };
        systems = [
          "x86_64-linux"
          "aarch64-linux"
        ];
      });

  # placeholders so `--override-input <name> <path>` can replace these tack pins
  inputs = {
    empty = {
      url = "file:///dev/null";
      flake = false;
    };
    android-translation-layer.follows = "empty";
    nixos-pixel-9pro.follows = "empty";
    springchick.follows = "empty";
    vanilla-mobile-nixos.follows = "empty";
  };
}
