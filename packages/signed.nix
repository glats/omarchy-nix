{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  qpdf,
  nss,
}:

# Qt Quick PDF signing app. Sources say it shells out to certutil and pk12util,
# which NSS ships in a separate `tools` output, so those go on the wrapper's
# PATH next to the libraries CMake links against.
stdenv.mkDerivation rec {
  pname = "signed";
  version = "0.3.2";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "signed";
    tag = "v${version}";
    hash = "sha256-gTaHcPbmHrXbg8qWuWrSgprEyy34imRrQUFPK4uBh0A=";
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
    qt6.qtwayland
    # Arch's poppler-qt6: the Qt6 Poppler build, which signed finds through
    # pkg-config's poppler-qt6.pc.
    qt6Packages.poppler
    qpdf
    nss
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  qtWrapperArgs = [
    "--prefix PATH : ${lib.makeBinPath [ nss.tools ]}"
  ];

  installPhase = ''
    runHook preInstall

    install -Dm755 signed "$out/bin/signed"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/signed/LICENSE"
    install -Dm644 ${src}/pkgbuild/signed.svg "$out/share/icons/hicolor/scalable/apps/signed.svg"
    install -Dm644 ${src}/pkgbuild/signed.desktop "$out/share/applications/signed.desktop"
    install -Dm644 ${src}/README.md "$out/share/doc/signed/README.md"

    runHook postInstall
  '';

  meta = {
    description = "Sign PDFs and fill them in with text and dates";
    homepage = "https://github.com/omacom/signed";
    license = lib.licenses.mit;
    mainProgram = "signed";
    platforms = lib.platforms.linux;
  };
}
