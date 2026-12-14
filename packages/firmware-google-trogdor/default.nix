{
  lib,
  stdenvNoCC,
  fetchFromGitLab,
}:
# Modem (MPSS) firmware for Qualcomm sc7180 "trogdor" Chromebooks.
#
# Not just for the modem: on trogdor the WCN3990 Wi-Fi firmware rides along in
# the modem DSP image, so ath10k_snoc has no radio at all without these. The
# -nolte variant is the one Wi-Fi-only boards (homestar, lazor, ...) want.
#
# Not redistributable by linux-firmware's standards, hence the vendored copy
# that postmarketOS also builds from. Single upstream commit, never updated.
stdenvNoCC.mkDerivation {
  pname = "firmware-google-trogdor";
  version = "0-unstable-2023-07-14";

  src = fetchFromGitLab {
    owner = "jenneron";
    repo = "firmware-google-trogdor";
    rev = "bae7f2275cd7ccd73111662e25b124c082f296ea";
    hash = "sha256-hmCTVr4HlGqIZ0LDyRzcSMieqIwn8t+Qb9SOQ8ieozM=";
  };

  dontBuild = true;

  # The DT firmware-name properties are relative to the firmware search path,
  # so the qcom/... prefix has to survive into $out/lib/firmware.
  installPhase = ''
    runHook preInstall
    mkdir -p $out/lib/firmware
    cp -r qcom $out/lib/firmware/
    runHook postInstall
  '';

  meta = {
    description = "Modem and Wi-Fi firmware for Google sc7180 trogdor Chromebooks";
    homepage = "https://gitlab.com/jenneron/firmware-google-trogdor";
    license = lib.licenses.unfree;
    platforms = [ "aarch64-linux" ];
  };
}
