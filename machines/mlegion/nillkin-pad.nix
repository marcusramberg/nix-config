{ pkgs, ... }:
{
  hardware.uinput.enable = true;

  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="hidraw", KERNELS=="0005:21CE:B907.*", TAG+="systemd", ENV{SYSTEMD_WANTS}+="nillkin-pad@%k.service"
  '';

  systemd.services."nillkin-pad@" = {
    description = "Nillkin Cube Pocket Keyboard 2 pad as a multitouch touchpad";
    bindsTo = [ "dev-%i.device" ];
    after = [ "dev-%i.device" ];
    serviceConfig.ExecStart = "${pkgs.python3}/bin/python3 ${./nillkin-pad.py} /dev/%i";
  };
}
