{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  wayland,
  wayland-protocols,
  wayland-scanner,
  ffmpeg,
  wl-clipboard,
}:

stdenv.mkDerivation rec {
  pname = "omaview";
  version = "0.1.2";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omaview";
    tag = "v${version}";
    hash = "sha256-+ZuJPfMCNDM2UT1+fXPCu9IAw3pn0HLzTJVa5MQ2SNs=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    qt6Packages.wrapQtAppsHook
    wayland-scanner
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtsvg
    qt6.qtwayland
    wayland
    wayland-protocols
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  # Chapters, subtitle tracks and audio details come from ffprobe, frames go to
  # the clipboard through wl-copy, and both are looked up on PATH.
  qtWrapperArgs = [
    "--prefix PATH : ${
      lib.makeBinPath [
        ffmpeg
        wl-clipboard
      ]
    }"
  ];

  # Upstream's PKGBUILD copies the README too; the install phase runs from the
  # CMake build directory, so read it from the source tree.
  postInstall = ''
    install -Dm644 ${src}/README.md "$out/share/doc/omaview/README.md"
  '';

  meta = {
    description = "Omarchy's picture viewer and media player";
    homepage = "https://github.com/omacom/omaview";
    license = lib.licenses.mit;
    mainProgram = "omaview";
    platforms = lib.platforms.linux;
  };
}
