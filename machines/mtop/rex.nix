{ inputs, ... }:

{
  ## Rex (superlogical.com/rex), the terminal multiplexer, set up as on black
  ## (bases/black-fjordxy's rex.nix): one login server, as root, that identifies
  ## each caller and runs a Rex server per account, as that account. The
  ## shared-server mode (`services.rex.enable`) would run every session as a
  ## `rex` system user, which is the wrong owner for marcus's shells.
  ##
  ## mtop runs its own server rather than attaching to another machine's, so
  ## its sessions live here.
  ##
  ## Tailscale Serve puts it on the tailnet at https://mtop.pig-crested.ts.net:7297.
  ## The module defaults to 7297 instead of 443 because Serve claims its port
  ## for every tailnet connection to the host. The Rex CLI tries both ports,
  ## so a client only needs the hostname.
  imports = [ inputs.rex.nixosModules.default ];

  services.rex.loginServer = {
    enable = true;
    # peer:1000 is marcus on the local socket. The tailscale principal is
    # marcus on any of his tailnet devices.
    accounts.marcus.principals = [
      "peer:1000"
      "tailscale:marcus.ramberg@gmail.com"
    ];
    defaults."tailscale:marcus.ramberg@gmail.com" = "marcus";
    tailscaleServe.enable = true;
  };

  # marcus's own Rex server as a user service (`systemctl --user status rex`),
  # so the shells in it outlive the graphical session. Without this the first
  # `rex` command starts one inside whichever Ghostty window ran it, with
  # --exit-empty. Lingering keeps the user manager, and so the server, up
  # across a logout. That is what lets a springchick test build be a logout
  # and login without losing every terminal. The module warns about lingering
  # on every build; this line is the answer to that warning.
  home-manager.sharedModules = [ inputs.rex.homeManagerModules.default ];
  home-manager.users.marcus.services.rex.enable = true;
  users.users.marcus.linger = true;

  # Program status from Rex (OSC 7501) in fjordxy: the activity page, the
  # blocked alert and the rail's pulse.
  programs.fjordxy.status.rex.enable = true;
}
