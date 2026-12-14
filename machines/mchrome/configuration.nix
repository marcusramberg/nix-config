# mchrome — Lenovo IdeaPad Duet 5 Chromebook (Google "homestar", Qualcomm sc7180
# "trogdor"). Not the MediaTek Duet; the two share nothing.
#
# Boots through depthcharge rather than UEFI: see nixos/depthcharge.nix. This
# config currently targets a USB-C stick, leaving the postmarketOS install on the
# internal eMMC untouched as a fallback. Moving to eMMC means repointing
# `boot.loader.depthcharge.partitions` and `fileSystems` at mmcblk1 and nothing
# else.
#
# Everything on this machine is mainline: Adreno 618, ath10k_snoc Wi-Fi,
# sc7180-rt5682-max98357a audio, Venus, cros_ec, gt7375p touch+stylus. No vendor
# kernel, no out-of-tree patches.
{
  pkgs,
  lib,
  ...
}:
{
  boot = {
    loader.depthcharge = {
      enable = true;
      # One slot for now: the stick only has room for the kernel partition and a
      # root. Add a second ChromeOS-kernel partition here to get A/B kernel
      # rollback once this lands on the eMMC.
      partitions = [ "/dev/disk/by-partlabel/MCHROME-KERN-A" ];
      dtbs = [ "qcom/sc7180-trogdor-homestar-r4.dtb" ];
      # depthchargectl reports boots-lzma-kernel for this board.
      compression = "lzma";
    };

    initrd.availableKernelModules = [
      # Root lives behind the USB-C port: the controller and both PHYs have to
      # come up in stage 1 or there is nothing to mount.
      "phy_qcom_qmp_combo"
      "phy_qcom_snps_femto_v2"
      "dwc3"
      "dwc3_qcom"
      "xhci_hcd"
      "xhci_plat_hcd"
      "usb_storage"
      "uas"
      "sd_mod"
      # Internal eMMC, for when this moves off the stick.
      "sdhci_msm"
      "cqhci"
      "mmc_block"
      # The detachable keyboard, so stage-1 prompts are answerable.
      "usbhid"
    ];

    # The USB PHYs probe late enough that the root device is not there yet when
    # stage 1 first looks.
    kernelParams = [ "rootwait" ];
  };

  fileSystems."/" = {
    device = "/dev/disk/by-label/MCHROME_ROOT";
    fsType = "ext4";
    options = [ "noatime" ];
  };

  hardware = {
    # a630_sqe.fw and a630_gmu.bin for the GPU, ath10k board data, and the QCA
    # bluetooth blobs. No zap shader: trogdor uses SECVID_TRUST_CNTL instead.
    enableRedistributableFirmware = true;
    # Wi-Fi depends on this despite the name. The WCN3990 radio firmware rides
    # along in the modem DSP image, which sc7180-trogdor.dtsi loads from
    # qcom/sc7180-trogdor/modem-nolte/. Without it ath10k_snoc finds no radio.
    firmware = [ pkgs.firmware-google-trogdor ];
    bluetooth.enable = true;
    sensor.iio.enable = true;
  };

  # 8GB of RAM and no swap partition on the stick.
  zramSwap.enable = true;

  networking.networkmanager.enable = true;
  # ath10k_snoc brings wlan0 up well after the rest of stage 2.
  systemd.services.NetworkManager-wait-online.enable = false;

  powerManagement.cpuFreqGovernor = "schedutil";
  services.power-profiles-daemon.enable = true;
  services.upower.enable = true;

  # Kryo 468 at 2.4GHz is not a build machine. Same arrangement as mpixel.
  nix = {
    buildMachines = [
      {
        system = "aarch64-linux";
        sshUser = "marcus";
        hostName = "mstudio";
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
        # 13.3" at 1920x1080, and it is a detachable: bigger targets than a
        # laptop, smaller than a phone.
        dpi = lib.mkDefault 2;
        layout = lib.mkDefault "auto";
        natural_scroll = true;
      };
      xkb = {
        layout = "no,us";
        options = "grp:win_space_toggle";
      };
    };
  };

  system.stateVersion = "26.05";
}
