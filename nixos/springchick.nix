# springchick as the desktop on fjordxy hosts, as on black (bases/black-fjordxy's
# springchick.nix). Imported by mtop and mwork.
#
# tuigreet starts springchick by default; niri (fjordxy) is still installed and
# can be picked with F3 in the greeter as the fallback. Roll back by removing
# this file from a host's configuration.nix imports.
#
# The module reaches past its own session in places (a polkit agent, keyring
# PAM on greetd). Each of those is pinned below so the niri session is unchanged.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  # springchick-session imports this into the user manager before starting the
  # compositor; niri-session sets it to "niri".
  inSpringchick = "XDG_CURRENT_DESKTOP=springchick";
in
{
  imports = [
    inputs.springchick.nixosModules.springchick
    inputs.fjordxy-controls.nixosModules.default
  ];

  # The tools behind the rail's drawers (fjordxy/controls): each is a user
  # service, started the first time something connects to its socket, and
  # found by its manifest under share/fjordxy/controls. springchick only
  # draws them, so without this its Wi-Fi drawer says the tool isn't
  # installed. Also puts `controls` on the path: `controls wifi` is the same
  # drawer in a terminal.
  programs = {
    fjordxy-controls.enable = true;

    springchick = {
      enable = true;

      # Phone parts off on a laptop.
      osk.enable = false;
      # fjordxy themes GTK/Qt through stylix. WhiteSur writes
      # /etc/xdg/kdeglobals and Kvantum's config, which collide with that.
      whitesur.enable = false;

      settings = {
        main = {
          dpi = lib.mkDefault 2; # the default, 3, is a phone
          layout = lib.mkDefault "auto";
          natural_scroll = true;
          # fjordxy-wallpaper (swaybg) is kept out of this session below, so
          # springchick draws fjordxy's default wallpaper itself.
          wallpaper = "${inputs.fjordxy}/nix/wallpaper.png";
          # The wallpaper in the gaps between columns too, not only behind Home.
          wallpaper_behind_windows = true;
        };

        # The same keyboard as the rest of the desktop hosts (nixos/desktop.nix).
        xkb = {
          inherit (config.services.xserver.xkb) layout variant options;
        };

        # These layer over springchick's built-in bindings (the omnibar, hjkl,
        # workspaces, column widths, media keys), so only our own are here.
        keybinds.binding = [
          {
            key = "Return";
            mods = [ "Super" ];
            command = "foot";
          }
          {
            key = "q";
            mods = [ "Super" ];
            action = "close-app";
          }
          {
            key = "Escape";
            mods = [ "Super" ];
            action = "home";
          }
        ];
      };
    };
  };

  # fjordxy's shell and wallpaper are WantedBy=graphical-session.target and
  # would come up here too: Quickshell with no NIRI_SOCKET, a second rail over
  # sc-bar's. Kept out of this session by a condition rather than stopped from
  # springchick's `startup`, so they never flash on screen.
  # They are home-manager units, so the condition goes there.
  home-manager.users.marcus.systemd.user.services = {
    fjordxy.Unit.ConditionEnvironment = "!${inSpringchick}";
    fjordxy-wallpaper.Unit.ConditionEnvironment = "!${inSpringchick}";
  };

  # The module turns on soteria for polkit prompts, bound to
  # graphical-session.target. Under niri the fjordxy shell is the polkit agent
  # (shell/Polkit.qml), so soteria runs in springchick's session only.
  systemd.user.services.polkit-soteria = {
    unitConfig.ConditionEnvironment = inSpringchick;
    wants = lib.mkForce [ ];
    requisite = [ "graphical-session.target" ];
  };

  # The module would unlock gnome-keyring from the greeter, which changes
  # niri's login too. It stays as the host has it.
  security.pam.services.greetd.enableGnomeKeyring = lib.mkForce false;

  # springchick is the session the host logs into. fjordxy's own greeter can only
  # start niri (FJORDXY_GREETER_SESSION is hardcoded), so greetd runs tuigreet
  # instead: springchick by default, and F3 lists every installed session, so
  # niri stays one key away as the fallback. --remember-session keeps
  # whichever was picked last.
  programs.fjordxy.desktop.greeter = "tuigreet";
  services.greetd.settings.default_session.command = lib.mkForce (
    lib.concatStringsSep " " [
      (lib.getExe pkgs.tuigreet)
      "--time --remember --remember-session --asterisks"
      "--sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions"
      "--cmd springchick-session"
    ]
  );
}
