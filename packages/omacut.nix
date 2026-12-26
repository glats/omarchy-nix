{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  qt6,
  qt6Packages,
  ffmpeg,
}:

stdenv.mkDerivation rec {
  pname = "omacut";
  version = "0.8.4";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omacut";
    tag = "v${version}";
    hash = "sha256-A85pIRlt4lE1sE3d8FNi9CPTmhu0cQf8Gdci1qHx0t8=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    qt6Packages.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtmultimedia
    qt6.qtwayland
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  # Trimming runs ffmpeg and reading the streams runs ffprobe, both looked up
  # on PATH (src/ffmpeg.cpp's toolPath).
  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ ffmpeg ]}"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 omacut "$out/bin/omacut"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/omacut/LICENSE"
    install -Dm644 ${src}/pkgbuild/omacut.svg "$out/share/icons/hicolor/scalable/apps/omacut.svg"
    install -Dm644 ${src}/pkgbuild/omacut.desktop "$out/share/applications/omacut.desktop"

    runHook postInstall
  '';

  meta = {
    description = "Dead-simple video length trimmer built with Qt Quick and ffmpeg";
    homepage = "https://github.com/omacom/omacut";
    license = lib.licenses.mit;
    mainProgram = "omacut";
    platforms = lib.platforms.linux;
  };
}
