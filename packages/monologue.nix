{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  libpulseaudio,
  libjpeg_turbo,
  ffmpeg,
}:

stdenv.mkDerivation rec {
  pname = "monologue";
  version = "0.4.1";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "monologue";
    tag = "v${version}";
    hash = "sha256-YksthuX2lXMYiYofvrlPElbiBB5p7g4eEEby8q13WLo=";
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
    libpulseaudio
    libjpeg_turbo
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  # Clips are cut and inspected with ffmpeg and ffprobe from PATH; the app says
  # so itself when they are missing (src/backend.cpp).
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ ffmpeg ]}"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 monologue "$out/bin/monologue"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/monologue/LICENSE"
    install -Dm644 ${src}/pkgbuild/monologue.svg "$out/share/icons/hicolor/scalable/apps/monologue.svg"
    install -Dm644 ${src}/pkgbuild/monologue.desktop "$out/share/applications/monologue.desktop"

    runHook postInstall
  '';

  meta = {
    description = "A simple, theme-synced webcam recorder for Omarchy";
    homepage = "https://github.com/omacom/monologue";
    license = lib.licenses.mit;
    mainProgram = "monologue";
    platforms = lib.platforms.linux;
  };
}
