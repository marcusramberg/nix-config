{ inputs, ... }:

{
  imports = [ inputs.rex.nixosModules.default ];

  services.rex.loginServer = {
    enable = true;
    accounts.marcus.principals = [
      "peer:1000"
      "tailscale:marcus.ramberg@gmail.com"
    ];
    defaults."tailscale:marcus.ramberg@gmail.com" = "marcus";
    tailscaleServe.enable = true;
  };
}
