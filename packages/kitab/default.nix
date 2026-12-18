{
  lib,
  rustPlatform,
  fetchFromGitHub,
  fetchurl,
  makeBinaryWrapper,
  pkg-config,
  python3,
  curl,
  fontconfig,
  freetype,
  libxcb,
  libxkbcommon,
  speechd-minimal,
  sqlite,
  vulkan-loader,
  wayland,
  xdg-utils,
}:

let
  # tools/patch_gpui.py builds the workspace's [patch.crates-io] copies from
  # these. It checks each against a SHA-256 of its own, the same ones as here.
  fetchCrateFile =
    {
      pname,
      version,
      hash,
    }:
    fetchurl {
      url = "https://static.crates.io/crates/${pname}/${pname}-${version}.crate";
      inherit hash;
    };

  patchedCrates = map fetchCrateFile [
    {
      pname = "gpui";
      version = "0.2.2";
      hash = "sha256-l5tFz6bscjtvQjMJFaGzdpuTDQKy1QX5aX+MpgK+5wc=";
    }
    {
      pname = "xim-ctext";
      version = "0.3.0";
      hash = "sha256-KsYacGLEDzw3tugu7u+DXVzHgktjKnJ4SomzljwzKEw=";
    }
    {
      pname = "mupdf-sys";
      version = "0.8.0";
      hash = "sha256-HCB1XpaU5D2kzo7i4CEdY4g8zNaNMU6k1RjAMe/ufY4=";
    }
  ];
in
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "kitab";
  version = "1.50.1";

  src = fetchFromGitHub {
    owner = "t21dev";
    repo = "kitab";
    tag = "v${finalAttrs.version}";
    hash = "sha256-74JQXShUl0W8+jdISjlFUVstlF9pFEgs7+Dq7j4S5gM=";
  };

  cargoHash = "sha256-Hixxit7GVZ3C58xYs7yUZC8hwe3WD345+DDpac0+AYE=";

  # The script downloads the three crates; point it at the store instead.
  postPatch = ''
    ${lib.concatMapStringsSep "\n" (crate: ''
      substituteInPlace tools/patch_gpui.py \
        --replace-fail "${crate.url}" "file://${crate}"
    '') patchedCrates}
    python3 tools/patch_gpui.py
    # On top of Kitab's own gpui patches, which is why it is not in `patches`.
    patch -p1 -d vendor/gpui-0.2.2 < ${./gpui-wayland-touch.patch}
  '';

  cargoBuildFlags = [ "--package=kitab" ];

  # Wants the Arabic fallback font fc-match would find; the sandbox has none.
  checkFlags = [ "--skip=every_epub_matches_expected_json" ];

  nativeBuildInputs = [
    makeBinaryWrapper
    pkg-config
    python3
    rustPlatform.bindgenHook # mupdf-sys
  ];

  buildInputs = [
    fontconfig
    freetype
    libxcb
    libxkbcommon
    sqlite
    wayland
  ];

  postInstall = ''
    install -Dm644 -t $out/share/applications packaging/linux/dev.t21.kitab.desktop
    install -Dm644 -t $out/share/metainfo packaging/linux/dev.t21.kitab.metainfo.xml
    install -Dm644 -t $out/share/mime/packages packaging/linux/dev.t21.kitab.xml
    install -Dm644 -t $out/share/thumbnailers packaging/linux/dev.t21.kitab.thumbnailer
    cp -r packaging/linux/icons $out/share/
  '';

  # blade loads Vulkan, gpui libwayland-client, and read aloud libspeechd.
  postFixup = ''
    patchelf $out/bin/kitab --add-rpath ${
      lib.makeLibraryPath [
        speechd-minimal
        vulkan-loader
        wayland
      ]
    }
    wrapProgram $out/bin/kitab --suffix PATH : ${
      lib.makeBinPath [
        curl # Look up, update check
        fontconfig # fc-match, for fallback fonts
        xdg-utils
      ]
    }
  '';

  meta = {
    description = "Desktop reader for PDF, ebooks, comics and Markdown, drawn on the GPU with GPUI";
    homepage = "https://kitab.t21.dev";
    changelog = "https://github.com/t21dev/kitab/blob/v${finalAttrs.version}/CHANGELOG.md";
    license = lib.licenses.agpl3Plus;
    mainProgram = "kitab";
    maintainers = with lib.maintainers; [ marcusramberg ];
    platforms = lib.platforms.linux;
  };
})
