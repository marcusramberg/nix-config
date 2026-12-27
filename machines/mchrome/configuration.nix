# mchrome — Lenovo IdeaPad Duet 5 Chromebook (Google "homestar", Qualcomm sc7180
# "trogdor").
#
# Boots through depthcharge rather than UEFI: see nixos/depthcharge.nix. Root is
# on the internal eMMC, which enumerates as mmcblk1; there is no SD slot and the
# second SD controller is disabled in the device tree.
#
{
  pkgs,
  lib,
  ...
}:
let
  # Upstream alsa-ucm-conf with the homestar speaker channel count corrected;
  # see the comment on ALSA_CONFIG_UCM2 below.
  ucmConf = pkgs.runCommand "alsa-ucm-conf-homestar" { } ''
    cp -r ${pkgs.alsa-ucm-conf}/share/alsa/ucm2 $out
    chmod -R u+w $out
    conf=$out/Qualcomm/sc7180/rt5682-max98357a/HiFi.conf
    grep -q 'PlaybackChannels 2' "$conf" \
      || { echo "UCM no longer declares PlaybackChannels 2; recheck this patch" >&2; exit 1; }
    sed -i '0,/PlaybackChannels 2/s//PlaybackChannels 4/' "$conf"
  '';
in
{
  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    loader.depthcharge = {
      enable = true;
      # depthcharge has no menu, so A/B is the only rollback : a kernel
      # that never reaches multi-user falls back to its predecessor.
      partitions = [
        "/dev/disk/by-partlabel/MCHROME-EMMC-A"
        "/dev/disk/by-partlabel/MCHROME-EMMC-B"
      ];
      dtbs = [ "qcom/sc7180-trogdor-homestar-r4.dtb" ];
      # for speed
      compression = "lz4";
    };

    #
    initrd = {
      luks.devices.root = {
        device = "/dev/disk/by-partlabel/MCHROME_EMMC";
        allowDiscards = true;
      };

      kernelModules = [
        # CONFIG_SC_DISPCC_7180 is a module and udev has no reason to load it in
        # stage 1, so msm otherwise comes up with no display clocks.
        "dispcc_sc7180"
        "gpucc_sc7180"
        "msm" # display controller and GPU
        # From 7.x sc7180.dtsi gives the DSI controller a refgen-supply. The
        # regulator is a module as well, and DSI does not probe without it,
        # which leaves DPU waiting just as a missing panel does.
        "qcom_refgen_regulator"
        # homestar's eDP bridge is parade,ps8640 on i2c@888000, not the
        # ti_sn65dsi86 other trogdor boards use.
        "i2c_qcom_geni"
        "parade_ps8640"
        # The panel is a Samsung ATNA33XC20 on the bridge's DP-AUX bus.
        # Until it binds the bridge chain is incomplete, so msm's DPU
        # waits for its DSI component and the screen stays dark.
        "panel_samsung_atna33xc20"
        "spi_geni_qcom"
        "cros_ec_spi"
        "cros_ec_dev"
        "pwm_cros_ec"
        "pwm_bl"
        # The EC's clock. systemd-cryptsetup keeps the passphrase in the kernel
        # keyring for 150s of wall-clock time so the greeter can sign in with
        # it. Without an RTC stage 1 runs at systemd's build date, and the
        # jump when stage 2 sets the clock expires the key on the spot.
        "rtc_cros_ec"
        # Root is here, so do not leave it to udev modalias matching.
        "mmc_block"
        # dwc3 and xhci are built in and probe early, but dwc3 cannot initialise
        # its core until both PHYs have bound, and then sits quietly in
        # deferred-probe limbo ("deferred probe pending: dwc3: failed to
        # initialize core").
        "phy_qcom_qusb2"
        "phy_qcom_qmp_combo"
        # The USB-C ports hang off two Realtek hubs ("usbbda,5411" under the dwc3
        # node).
        "onboard_usb_dev"
        # RESET_QCOM_PDC is a module while RESET_QCOM_AOSS is built in, so the
        # modem remoteproc finds only one of its two reset controllers and fails
        # with "failed to acquire pdc reset" until this loads. No modem means no
        # Wi-Fi;
        "reset_qcom_pdc"
      ];

      # msm's DPU binds only when every component is ready, and the GPU wants
      # qcom/a630_sqe.fw.
      extraFirmwarePaths = [
        "qcom/a630_sqe.fw.zst"
        "qcom/a630_gmu.bin.zst"
      ];

      availableKernelModules = [
        "dwc3"
        "dwc3_qcom"
        "xhci_hcd"
        "xhci_plat_hcd"
        "usb_storage"
        "uas"
        "sd_mod"
        # Internal eMMC
        "sdhci_msm"
        "cqhci"
        "mmc_block"
        # The detachable keyboard
        "usbhid"
        # The gt7375p touchscreen, for the on-screen keyboard at the LUKS
        # prompt when the keyboard is off.
        "i2c_hid_of_goodix"
        "hid_multitouch"
      ];
    };

    kernelParams = [
      # The USB PHYs probe late enough that the root device is not there yet
      # when stage 1 first looks.
      "rootwait"
      # sc7180-trogdor.dtsi points chosen/stdout-path at serial0,
      "console=tty0"
      # ramoops lives in RAM, and recovering from a halted panic means holding
      # the power button, which cold-cycles it away. Reboot instead.
      "panic=5"
      # A driver whose supplier is still missing when this expires gets -ENODEV
      # rather than another retry. The default 10s is up before stage 2 has
      # loaded its share of the SoC drivers. postmarketOS sets the same value.
      "deferred_probe_timeout=30"
    ];

    kernelPatches = [
      {
        name = "mchrome-ramoops";
        patch = null;
        # nixpkgs' common config already sets these to `m`, which is a
        # conflict, so each needs mkForce.
        structuredExtraConfig = lib.mapAttrs (lib.const lib.mkForce) (
          with lib.kernel;
          {
            PSTORE_RAM = yes;
            PSTORE_CONSOLE = yes;
            PSTORE_PMSG = yes;
          }
        );
      }
      {
        # The camera receiver. Not upstream; see the patch and camera.dts.
        name = "camss-sc7180";
        patch = ./camss-sc7180.patch;
      }
      {
        # Without this the rear camera fails to start under libcamera.
        name = "ov8856-get-fmt";
        patch = ./ov8856-get-fmt.patch;
      }
    ];
  };

  fileSystems."/" = {
    device = "/dev/mapper/root";
    fsType = "ext4";
    options = [
      "noatime"
      # Wait indefinitely for the LUKS passphrase instead of dropping to
      # emergency mode after the default 90s device timeout.
      "x-systemd.device-timeout=0"
    ];
  };

  hardware = {
    enableRedistributableFirmware = true;
    # Wi-Fi depends on this despite the name. The WCN3990 radio firmware rides
    # along in the modem DSP image, which sc7180-trogdor.dtsi loads from
    # qcom/sc7180-trogdor/modem-nolte/.
    firmware = [ pkgs.firmware-google-trogdor ];
    bluetooth.enable = true;
    sensor.iio.enable = true;
    deviceTree.overlays = [
      {
        name = "camera";
        dtsFile = ./camera.dts;
      }
    ];
  };

  # 8GB of RAM and no swap partition on the stick.
  zramSwap.enable = true;

  networking.networkmanager.enable = true;

  environment.systemPackages = with pkgs; [
    android-tools
    kitab
    ltbox
  ];

  powerManagement.cpuFreqGovernor = "schedutil";
  services = {
    power-profiles-daemon.enable = true;
    upower.enable = true;
    journald.settings.Journal.Storage = "persistent";
    # springchick binds the power key itself: short blanks or wakes the panel,
    # long powers off. logind's default powers off on the short press.
    logind.settings.Login.HandlePowerKey = "ignore";
    # uaccess on Qualcomm 9008 (EDL) and the Lenovo and Google adb ids, and
    # it keeps ModemManager from probing the EDL serial port.
    udev.packages = [ pkgs.ltbox ];
  };

  # Kryo 468 at 2.4GHz is not a build machine. Same arrangement as mpixel.
  nix = {
    buildMachines = [
      {
        system = "aarch64-linux";
        sshUser = "marcus";
        hostName = "multron";
        protocol = "ssh-ng";
        supportedFeatures = [
          "kvm"
          "nixos-test"
          "big-parallel"
          "benchmark"
        ];
        maxJobs = 4;
      }
    ];
    settings.max-jobs = 0;
  };

  programs.springchick = {
    enable = true;
    osk.enable = true;
    settings = {
      main = {
        dpi = lib.mkForce 1.3;
        layout = lib.mkDefault "auto";
        natural_scroll = true;
        lock_on_blank = true;
      };
      xkb = {
        layout = "us,no";
      };
    };
  };

  boot.kernelModules = [ "qcom_rmtfs_mem" ];

  systemd = {
    # ath10k_snoc brings wlan0 up well after the rest of stage 2.
    services = {
      NetworkManager-wait-online.enable = false;
      rmtfs = {
        description = "Qualcomm remote filesystem service (modem EFS)";
        wantedBy = [ "multi-user.target" ];
        before = [ "NetworkManager.service" ];
        serviceConfig = {
          ExecStart = "${pkgs.rmtfs}/bin/rmtfs -r -s -o /var/lib/rmtfs";
          Restart = "always";
          RestartSec = 1;
          StateDirectory = "rmtfs";
        };
        preStart = ''
          for f in modem_fs1 modem_fs2 modem_fsc modem_fsg; do
            [ -e "/var/lib/rmtfs/$f" ] || ${pkgs.coreutils}/bin/truncate -s 2M "/var/lib/rmtfs/$f"
          done
        '';
      };

      modem-remoteproc = {
        description = "Boot the sc7180 modem DSP, which hosts the Wi-Fi firmware";
        wantedBy = [ "multi-user.target" ];
        # rmtfs has to be answering before the modem starts, or it watchdogs.
        after = [ "rmtfs.service" ];
        requires = [ "rmtfs.service" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          # The remoteproc index is not stable (the audio DSP registers one too),
          # so match on the device name.
          for i in $(seq 30); do
            for d in /sys/class/remoteproc/remoteproc*; do
              [ -e "$d/name" ] || continue
              if [ "$(cat "$d/name")" = "4080000.remoteproc" ]; then
                if [ "$(cat "$d/state")" != "running" ]; then
                  echo start > "$d/state"
                fi
                exit 0
              fi
            done
            ${pkgs.coreutils}/bin/sleep 1
          done
          echo "modem remoteproc never appeared" >&2
          exit 1
        '';
      };
    };
    user.services = {
      pipewire.environment.ALSA_CONFIG_UCM2 = ucmConf;
      wireplumber.environment.ALSA_CONFIG_UCM2 = ucmConf;
      # springchick blanks the panel after 10 idle minutes and leaves it at
      # that. It does not set logind's idle hint, so IdleAction never fires;
      # it does speak ext-idle-notify.
      swayidle = {
        description = "Suspend on idle, on battery";
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        wantedBy = [ "graphical-session.target" ];
        # swayidle runs its commands through `sh -c`.
        path = [ pkgs.bash ];
        serviceConfig = {
          ExecStart = "${lib.getExe pkgs.swayidle} -w timeout 900 'systemd-ac-power || systemctl suspend'";
          Restart = "on-failure";
        };
      };
    };

  };

  # The homestar speaker DAI ("MultiMedia1 multicodec-1") takes exactly 4
  # channels at 48kHz S16_LE, but upstream alsa-ucm-conf declares
  # PlaybackChannels 2. ACP opens the PCM with the UCM's count,
  # set_channels(2) returns EINVAL, and since every profile in the HiFi verb
  # includes Speaker they are all dropped: the card is left offering only "off"
  # and "pro-audio", with no sinks or sources. Patching the count makes the
  # normal profile work.
  #
  environment.sessionVariables.ALSA_CONFIG_UCM2 = ucmConf;

  # Don't load secrets we don't need
  profiles.agenix.secrets = [ "nixAccessTokens" ];

  # With Storage=auto journald only uses /var/log/journal if something already
  # created it, so a boot that dies before the desktop leaves nothing behind.
  # ramoops covers the kernel; this covers userspace.

  system.stateVersion = "26.05";
  virtualisation = {
    docker.enable = true;
  };
}
