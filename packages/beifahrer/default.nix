{
  lib,
  stdenv,
  fetchFromGitLab,
  meson,
  ninja,
  pkg-config,
  blueprint-compiler,
  desktop-file-utils,
  gettext,
  python3,
  wrapGAppsHook4,
  glib,
  gmp,
  gsettings-desktop-schemas,
  gst_all_1,
  gtk4,
  libadwaita,
  libplist,
  nettle,
  pipewire,
  kmod,
  mutter,
  nftables,
}:
stdenv.mkDerivation {
  pname = "beifahrer";
  version = "0.6.2-unstable-2027-01-01";

  src = fetchFromGitLab {
    owner = "jbrummer";
    repo = "beifahrer";
    rev = "db7cbae8738551b06a6b1c538444525a7699cedc";
    hash = "sha256-foVhKK4CZ97I6fCDJTezBw8QLuNW1BUoA/jtnKj6ZeY=";
  };

  postPatch = ''
    patchShebangs tests

    # The daemon reads /etc/beifahrer.conf (see mesonFlags); the sample still
    # goes to $out/etc.
    substituteInPlace data/meson.build \
      --replace-fail "install_dir: prefix / get_option('sysconfdir')" "install_dir: prefix / 'etc'"

    # The car's packets have to get past the NixOS firewall, whose table is not
    # called "filter". Needs networking.nftables.enable.
    substituteInPlace daemon/carnet.c \
      --replace-fail '"inet", "filter", "input"' '"inet", "nixos-fw", "input"'

    # beifahrerd runs modprobe and nft; systemd's PATH has neither.
    echo "Environment=PATH=${
      lib.makeBinPath [
        kmod
        nftables
      ]
    }" >> data/beifahrerd.service.in
  '';

  nativeBuildInputs = [
    meson
    ninja
    pkg-config
    blueprint-compiler
    desktop-file-utils
    gettext
    glib # gdbus-codegen, glib-compile-schemas
    gtk4 # gtk4-update-icon-cache
    python3 # tests/test-iap2.py
    wrapGAppsHook4
  ];

  buildInputs = [
    glib
    gmp
    gsettings-desktop-schemas
    gtk4
    libadwaita
    libplist
    nettle
    pipewire # also pipewiresrc
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-ugly # x264enc
    gst_all_1.gst-libav # avenc_aac, for the sound without a cable
  ];

  # Both are compiled in as prefix / dir; the serial number is written to
  # localstatedir.
  mesonFlags = [
    "--sysconfdir=/etc"
    "--localstatedir=/var"
  ];

  doCheck = true;

  # The car's display is a `mutter --headless` of its own; the session's comes
  # first if it is on PATH.
  preFixup = ''
    gappsWrapperArgs+=(--suffix PATH : ${lib.makeBinPath [ mutter ]})
  '';

  meta = {
    description = "Use a car's CarPlay display as a second screen of a Linux phone";
    homepage = "https://gitlab.com/jbrummer/beifahrer";
    license = lib.licenses.gpl3Plus;
    platforms = lib.platforms.linux;
    mainProgram = "beifahrer";
  };
}
