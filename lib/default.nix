{ inputs }:
let
  mkNixHost = import ./mkNixHost.nix { inherit inputs; };
in
{
  inherit mkNixHost;
  mkDesktopHost = name: options: mkNixHost name (options // { desktop = true; });
  mkHMConfig = import ./mkHMConfig.nix { inherit inputs; };
}
