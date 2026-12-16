{
  config,
  options,
  inputs,
  lib,
  pkgs,
  ...
}:

with builtins;
with lib;
let
  inherit (inputs) agenix;
  secretsDir = ../secrets;
  secretsFile = "${secretsDir}/agenix-rules.nix";
in
{
  options.profiles.agenix.secrets = mkOption {
    type = types.nullOr (types.listOf types.str);
    default = null;
    example = [ "nixAccessTokens" ];
    description = ''
      Which secrets to deploy to this host, or `null` for every secret in
      {file}`secrets/`.

      Declaring every `.age` file everywhere is cheap on a desktop and not on a
      small machine: NixOS's systemd stage 1 runs activation in the initrd, so
      every secret is decrypted serially before the boot continues. On mchrome
      that was 31 secrets at roughly 175ms each, for the one it reads.

      Secrets also land decrypted in {file}`/run/agenix`, so a host declared
      every secret keeps a plaintext copy of the fleet's credentials while it
      runs.
    '';
  };

  config = {
    environment.systemPackages = [ agenix.packages.${pkgs.stdenv.hostPlatform.system}.agenix ];

    age = {
      secrets =
        let
          all =
            if pathExists secretsFile then
              mapAttrs' (
                n: _:
                nameValuePair (removeSuffix ".age" n) {
                  file = "${secretsDir}/${n}";
                  owner = mkDefault "root";
                }
              ) (import secretsFile)
            else
              { };
          wanted = config.profiles.agenix.secrets;
          missing = filter (n: !(all ? ${n})) (if wanted == null then [ ] else wanted);
        in
        if wanted == null then
          all
        else if missing != [ ] then
          throw "profiles.agenix.secrets names secrets that do not exist in secrets/: ${concatStringsSep ", " missing}"
        else
          getAttrs wanted all;
      identityPaths =
        options.age.identityPaths.default
        ++ (filter pathExists [
          "/home/marcus/.ssh/id_ed25519"
        ]);
    };
  };
}
