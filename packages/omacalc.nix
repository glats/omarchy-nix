{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  qt6,
  qt6Packages,
}:

# Like omawrite, the CMakeLists has no install() rules; this follows the
# upstream PKGBUILD's manual copies.
stdenv.mkDerivation rec {
  pname = "omacalc";
  version = "0.4.2";

  src = fetchFromGitHub {
    owner = "omacom-io";
    repo = "omacalc";
    tag = "v${version}";
    hash = "sha256-7VnysQdDX9I/a1hQZjcZlvLy9ioxeC4UDls/FSYIQtw=";
  };

  nativeBuildInputs = [
    cmake
    ninja
    qt6Packages.wrapQtAppsHook
  ];

  buildInputs = [
    qt6.qtbase
    qt6.qtdeclarative
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  installPhase = ''
    runHook preInstall

    install -Dm755 omacalc "$out/bin/omacalc"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/omacalc/LICENSE"
    install -Dm644 ${src}/fonts/OFL.txt "$out/share/licenses/omacalc/OFL.txt"
    install -Dm644 ${src}/pkgbuild/omacalc.svg "$out/share/icons/hicolor/scalable/apps/omacalc.svg"
    install -Dm644 ${src}/pkgbuild/omacalc.desktop "$out/share/applications/omacalc.desktop"

    runHook postInstall
  '';

  meta = {
    description = "Dead-simple calculator built with Qt Quick";
    homepage = "https://github.com/omacom/omacalc";
    license = with lib.licenses; [
      mit
      ofl
    ];
    mainProgram = "omacalc";
    platforms = lib.platforms.linux;
  };
}
