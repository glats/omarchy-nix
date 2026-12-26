{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  libwebp,
  zlib,
  ffmpeg,
  source-highlight,
}:

# Markdown presentations. The build reads its version from the source
# directory name, hype-<version>, which GitHub's tarball already provides.
stdenv.mkDerivation rec {
  pname = "hype";
  version = "0.7.1";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "hype";
    tag = "v${version}";
    hash = "sha256-LeON8trdFa2xlLkSnBDXkuXs2pL9wKzh/FQFay47+Rw=";
  };

  # CMakeLists takes the version from the source directory's name, hype-<v>,
  # and falls back to `git describe` when it does not match.
  postUnpack = ''
    mv source ${pname}-${version}
    sourceRoot=${pname}-${version}
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    qt6Packages.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtimageformats
    qt6.qtsvg
    qt6.qtwayland
    libwebp
    zlib
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  # Video in slides goes through ffprobe/ffmpeg, and code blocks are coloured
  # by source-highlight, all from PATH. Qt's Pdf module is test-only here (the
  # exports are written with QPdfWriter and read back by the tests).
  qtWrapperArgs = [
    "--prefix PATH : ${
      lib.makeBinPath [
        ffmpeg
        source-highlight
      ]
    }"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 hype "$out/bin/hype"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/hype/LICENSE"
    install -Dm644 ${src}/pkgbuild/hype.svg "$out/share/icons/hicolor/scalable/apps/hype.svg"
    install -Dm644 ${src}/pkgbuild/hype.desktop "$out/share/applications/hype.desktop"
    install -Dm644 ${src}/README.md "$out/share/doc/hype/README.md"

    runHook postInstall
  '';

  meta = {
    description = "Simple Markdown presentations with a visual slide editor";
    homepage = "https://github.com/omacom/hype";
    license = lib.licenses.mit;
    mainProgram = "hype";
    platforms = lib.platforms.linux;
  };
}
