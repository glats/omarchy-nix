{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  qt6,
  qt6Packages,
}:

# The CMakeLists has no install() rules, so this repeats what the upstream
# PKGBUILD's package() copies by hand.
stdenv.mkDerivation rec {
  pname = "omawrite";
  version = "0.7.9";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omawrite";
    tag = "v${version}";
    hash = "sha256-7v2t5Wc4z/brg0KfgyE4t/qMykAI0QmlljMHe3+FXtA=";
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

  # The install phase runs inside CMake's build directory, so the binary comes
  # from there and the rest from the source tree.
  installPhase = ''
    runHook preInstall

    install -Dm755 omawrite "$out/bin/omawrite"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/omawrite/LICENSE"
    install -Dm644 ${src}/fonts/OFL.txt "$out/share/licenses/omawrite/OFL.txt"
    # The launcher, its icon and its file associations: Markdown and plain
    # text point here through the desktop entry's MimeType.
    install -Dm644 ${src}/pkgbuild/omawrite.svg "$out/share/icons/hicolor/scalable/apps/omawrite.svg"
    install -Dm644 ${src}/pkgbuild/omawrite.desktop "$out/share/applications/omawrite.desktop"

    runHook postInstall
  '';

  meta = {
    description = "Dead-simple Markdown writing app built with Qt Quick";
    homepage = "https://github.com/omacom/omawrite";
    license = with lib.licenses; [
      mit
      ofl
    ];
    mainProgram = "omawrite";
    platforms = lib.platforms.linux;
  };
}
