{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  qt6,
  qt6Packages,
  fontconfig,
}:

# Omarchy's text editor for config files. The CMakeLists has no install()
# rules, so this repeats the upstream PKGBUILD's manual copies, and names the
# source directory plain-<version> because the build reads its version from it.
stdenv.mkDerivation rec {
  pname = "plain";
  version = "0.4.3";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "plain";
    tag = "v${version}";
    hash = "sha256-o8H6K9kQIVI3QVHid1UZyE5xoilGyGiS4LTkhxt0Rog=";
  };

  # CMakeLists takes the version from the source directory's name, plain-<v>,
  # and falls back to `git describe` when it does not match.
  postUnpack = ''
    mv source ${pname}-${version}
    sourceRoot=${pname}-${version}
  '';

  nativeBuildInputs = [
    cmake
    ninja
    qt6Packages.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
    qt6.qtwayland
    fontconfig
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  installPhase = ''
    runHook preInstall

    install -Dm755 plain "$out/bin/plain"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/plain/LICENSE"
    install -Dm644 ${src}/pkgbuild/plain.svg "$out/share/icons/hicolor/scalable/apps/plain.svg"
    install -Dm644 ${src}/pkgbuild/plain.desktop "$out/share/applications/plain.desktop"
    install -Dm644 ${src}/README.md "$out/share/doc/plain/README.md"

    runHook postInstall
  '';

  meta = {
    description = "Omarchy's text editor for config files";
    homepage = "https://github.com/omacom/plain";
    license = lib.licenses.mit;
    mainProgram = "plain";
    platforms = lib.platforms.linux;
  };
}
