{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  systemdLibs,
  wayland,
  libxkbcommon,
  libGL,
  vulkan-loader,
  dbus,
  libx11,
  libxcursor,
  libxi,
  libxcb,
}:
let
  debs = {
    aarch64-linux = {
      arch = "arm64";
      hash = "sha256-wfbvU5P/h/AlsD3XStx5ZaZqq6DHURLJCy4uNU8ih9w=";
    };
    x86_64-linux = {
      arch = "amd64";
      hash = "sha256-QXXLUox59IYK1PZZRZangi6nSbkV3twY3U/WHcXrrrI=";
    };
  };
  deb = debs.${stdenv.hostPlatform.system};
in
stdenv.mkDerivation (finalAttrs: {
  pname = "ltbox";
  version = "3.4.0";

  # Prebuilt release. The .deb is the one asset that has the udev rule, the
  # desktop entry and the icon next to the binary; the tarball is binary only.
  src = fetchurl {
    url = "https://github.com/miner7222/LTBox/releases/download/v${finalAttrs.version}/ltbox_${finalAttrs.version}_${deb.arch}.deb";
    inherit (deb) hash;
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
  ];
  buildInputs = [
    systemdLibs # libudev
    (lib.getLib stdenv.cc.cc)
  ];
  # winit, wgpu and rfd dlopen these; without them it stops with NoWaylandLib.
  # getLib: dbus keeps libdbus-1.so, which the file picker needs, out of "out".
  runtimeDependencies = map lib.getLib [
    wayland
    libxkbcommon
    libGL
    vulkan-loader
    dbus
    libx11
    libxcursor
    libxi
    libxcb
  ];

  installPhase = ''
    runHook preInstall
    install -Dm755 usr/bin/ltbox $out/bin/ltbox
    install -Dm644 usr/lib/udev/rules.d/51-ltbox-qcom.rules -t $out/lib/udev/rules.d
    install -Dm644 usr/share/applications/io.github.miner7222.LTBox.desktop -t $out/share/applications
    install -Dm644 usr/share/icons/hicolor/scalable/apps/io.github.miner7222.LTBox.svg \
      -t $out/share/icons/hicolor/scalable/apps
    substituteInPlace $out/share/applications/io.github.miner7222.LTBox.desktop \
      --replace-fail "Exec=/usr/bin/ltbox" "Exec=ltbox"
    runHook postInstall
  '';

  meta = with lib; {
    description = "Firmware flashing, rooting and Qualcomm EDL tool for Lenovo tablets";
    homepage = "https://github.com/miner7222/LTBox";
    license = licenses.gpl3Plus;
    sourceProvenance = [ sourceTypes.binaryNativeCode ];
    platforms = builtins.attrNames debs;
    mainProgram = "ltbox";
  };
})
