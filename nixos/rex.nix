{ inputs, ... }:

{
  imports = [ inputs.rex.nixosModules.default ];

  services.rex.loginServer = {
    enable = true;
    accounts.marcus.principals = [
      "peer:1000"
      "tailscale:marcus.ramberg@gmail"
    ];
    defaults."tailscale:marcus.ramberg@gmail" = "marcus";
    tailscaleServe.enable = true;
  };
}
