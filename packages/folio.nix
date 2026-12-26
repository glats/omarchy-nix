{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  glib,
  fontconfig,
  wayland,
  zlib,
  libarchive,
}:

# Omarchy's file manager. nixpkgs also has a `folio`, an unrelated GNOME notes
# app, so the flake exposes this one as `omarchy-folio` (see flake.nix); the
# binary and the desktop entry keep upstream's names.
stdenv.mkDerivation rec {
  pname = "folio";
  version = "0.8.7";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "folio";
    tag = "v${version}";
    hash = "sha256-qv7+JPa//0fEZhP2y13YbO8s285XSHtVtfJ8BJQtFlY=";
  };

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
    qt6.qtsvg
    qt6.qtwayland
    glib
    fontconfig
    wayland
    zlib
  ];

  cmakeFlags = [
    "-DCMAKE_BUILD_TYPE=Release"
    # The tests need Qt Test and run offscreen; packaging builds the app only.
    "-DBUILD_TESTING=OFF"
  ];

  # Compressing and extracting shell out to bsdtar, which is libarchive's, and
  # the Tailscale/transcode plugins call tailscale, jq and ffmpeg from PATH.
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ libarchive ]}"
  ];

  # Its own install rules cover the binary, both desktop entries, the
  # xdg-desktop-portal and FileManager1 services (with the store binary path
  # substituted in), the icon, the licence, and the bundled plugins.
  meta = {
    description = "Omarchy's file manager";
    homepage = "https://github.com/omacom/folio";
    license = lib.licenses.mit;
    mainProgram = "folio";
    platforms = lib.platforms.linux;
  };
}
