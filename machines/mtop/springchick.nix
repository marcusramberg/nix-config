# springchick as mtop's desktop, as on black (bases/black-fjordxy's
# springchick.nix).
#
# tuigreet starts springchick by default; niri (fjordxy) is still installed and
# can be picked with F3 in the greeter as the fallback. Roll back by removing
# this file from configuration.nix's imports.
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
  imports = [ inputs.springchick.nixosModules.springchick ];

  programs.springchick = {
    enable = true;

    # Phone parts off on a laptop.
    osk.enable = false;
    # fjordxy themes GTK/Qt through stylix. WhiteSur writes
    # /etc/xdg/kdeglobals and Kvantum's config, which collide with that.
    whitesur.enable = false;

    settings = {
      main = {
        dpi = 2; # the default, 3, is a phone
        # 1440×900 logical is 0.63, under the 0.7 threshold: columns.
        layout = "auto";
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

      # A binding list REPLACES springchick's defaults, so this restates the
      # ones worth keeping and adds fjordxy's fingers for the new actions.
      # Names checked against config.example.toml on the branch.
      keybinds.binding = [
        {
          key = "Return";
          mods = [ "Super" ];
          command = "ghostty";
        }
        {
          key = "space";
          mods = [ "Super" ];
          action = "search";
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
        {
          key = "f";
          mods = [ "Super" ];
          action = "toggle-fullscreen";
        }
        {
          key = "o";
          mods = [ "Super" ];
          action = "overview";
        }
        {
          key = "r";
          mods = [ "Super" ];
          action = "cycle-column-width";
        }

        {
          key = "h";
          mods = [ "Super" ];
          action = "window-left";
        }
        {
          key = "l";
          mods = [ "Super" ];
          action = "window-right";
        }
        {
          key = "j";
          mods = [ "Super" ];
          action = "workspace-down";
        }
        {
          key = "k";
          mods = [ "Super" ];
          action = "workspace-up";
        }
        {
          key = "j";
          mods = [
            "Super"
            "Shift"
          ];
          action = "move-window-down";
        }
        {
          key = "k";
          mods = [
            "Super"
            "Shift"
          ];
          action = "move-window-up";
        }
        {
          key = "1";
          mods = [ "Super" ];
          action = "workspace-1";
        }
        {
          key = "2";
          mods = [ "Super" ];
          action = "workspace-2";
        }
        {
          key = "3";
          mods = [ "Super" ];
          action = "workspace-3";
        }
        {
          key = "4";
          mods = [ "Super" ];
          action = "workspace-4";
        }

        {
          key = "Tab";
          mods = [ "Super" ];
          action = "switcher-next";
        }
        {
          key = "ISO_Left_Tab";
          mods = [
            "Super"
            "Shift"
          ];
          action = "switcher-prev";
        }
        {
          key = "Print";
          action = "screenshot";
        }
        {
          key = "XF86AudioRaiseVolume";
          action = "volume-up";
        }
        {
          key = "XF86AudioLowerVolume";
          action = "volume-down";
        }
        {
          key = "XF86AudioMute";
          action = "volume-mute";
        }
      ];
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
  # niri's login too. It stays as mtop has it.
  security.pam.services.greetd.enableGnomeKeyring = lib.mkForce false;

  # springchick is the session mtop logs into. fjordxy's own greeter can only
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
