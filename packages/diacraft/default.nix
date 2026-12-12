{
  lib,
  stdenv,
  rustPlatform,
  fetchFromGitHub,
  installShellFiles,
  dbus,
  libGL,
  libx11,
  libxcb,
  libxcursor,
  libxi,
  libxkbcommon,
  vulkan-loader,
  wayland,
}:

rustPlatform.buildRustPackage (finalAttrs: {
  pname = "diacraft";
  version = "0.2.6";

  src = fetchFromGitHub {
    owner = "intergrado";
    repo = "diacraft";
    tag = "v${finalAttrs.version}";
    hash = "sha256-G43+kZWvMr4n6Q3Rkn087bd20zxF8MBTx+u0T/PUMWY=";
  };

  cargoHash = "sha256-ONa7Z9a4Mk2iUMPyNoqnCK/W2Sk/hrEvqWwIWD4SzKU=";

  # build.rs asks git for the build line and year shown in the About panel;
  # without a checkout they read "unknown" and SOURCE_DATE_EPOCH's 1980.
  env = {
    DIACRAFT_BUILD_GIT = "v${finalAttrs.version}";
    DIACRAFT_BUILD_YEAR = "2026";
  };

  nativeBuildInputs = [ installShellFiles ];

  # Skip xtask (a default workspace member) and the wasm web app
  cargoBuildFlags = [
    "--package"
    "diacraft"
    "--package"
    "diacraft-cli"
  ];
  doCheck = false;

  postInstall = ''
    install -Dm644 -t $out/share/applications packaging/linux/app.diacraft.desktop
    install -Dm644 assets/branding/diacraft-icon-256.png $out/share/icons/hicolor/256x256/apps/app.diacraft.png
    cp -r packaging/linux/documents/{mime,icons} $out/share/
  ''
  + lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform) ''
    for program in diacraft diacraft-cli; do
      installShellCompletion --cmd $program \
        --bash <($out/bin/diacraft-cli completions bash --program $program) \
        --fish <($out/bin/diacraft-cli completions fish --program $program) \
        --zsh <($out/bin/diacraft-cli completions zsh --program $program)
    done
    for page in $($out/bin/diacraft-cli man --list); do
      $out/bin/diacraft-cli man $page > $page.1
      installManPage $page.1
    done
  '';

  # dlopened
  postFixup = ''
    patchelf --add-rpath ${
      lib.makeLibraryPath [
        dbus
        libGL
        libx11
        libxcb
        libxcursor
        libxi
        libxkbcommon
        vulkan-loader
        wayland
      ]
    } $out/bin/diacraft
  '';

  meta = {
    description = "Diagram editor that opens, edits and saves Visio and OpenDocument drawings";
    homepage = "https://diacraft.dev";
    license = with lib.licenses; [
      asl20
      mit
    ];
    mainProgram = "diacraft";
    maintainers = with lib.maintainers; [ marcusramberg ];
    platforms = lib.platforms.linux;
  };
})
