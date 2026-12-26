{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  ninja,
  pkg-config,
  qt6,
  qt6Packages,
  kdePackages,
  wayland,
  wayland-protocols,
  wayland-scanner,
  libdeflate,
  tesseract,
  wl-clipboard,
  xdg-utils,
}:

# Omarchy's screenshot and annotation overlay. Its CMakeLists reads the version
# from the source directory name (omasnap-<version>) when the tree has no .git
# and no -DOMASNAP_VERSION was given, so the sources are renamed on unpack.
stdenv.mkDerivation rec {
  pname = "omasnap";
  version = "1.27.0";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omasnap";
    tag = "v${version}";
    hash = "sha256-filquoTe+UG0OrttEuFKhk8AxXJWe11Ju9olR57BYnA=";
  };

  postUnpack = ''
    mv source ${pname}-${version}
    sourceRoot=${pname}-${version}
  '';

  nativeBuildInputs = [
    cmake
    ninja
    pkg-config
    qt6Packages.wrapQtAppsHook
    wayland-scanner
  ];

  buildInputs = [
    qt6.qtbase
    kdePackages.layer-shell-qt
    wayland
    wayland-protocols
    libdeflate
    tesseract
  ];

  cmakeFlags = [ "-DCMAKE_BUILD_TYPE=Release" ];

  # enable_testing() in the CMakeLists is unconditional, so the test binary and
  # the stitcher would be compiled too. Only the app is packaged.
  buildFlags = [
    "--target"
    "omasnap"
  ];

  # The protocols the CMakeLists generates code from are named by absolute
  # path under /usr/share/wayland-protocols, which NixOS does not have. Point
  # them at this build's copy instead of patching four lines out of the list.
  postPatch = ''
    substituteInPlace CMakeLists.txt \
      --replace-fail "/usr/share/wayland-protocols" "${wayland-protocols}/share/wayland-protocols"
  '';

  # hyprctl is asked for the monitor layout and the clients; the editor runs
  # tesseract for OCR, wl-copy/wl-paste for the clipboard and xdg-open for the
  # notification's Open button.
  qtWrapperArgs = [
    "--prefix PATH : ${
      lib.makeBinPath [
        tesseract
        wl-clipboard
        xdg-utils
      ]
    }"
  ];

  # The install rules cover the binary, the desktop entry, the icon and the
  # bundled font licences; Arch adds the project's own README and LICENSE.
  postInstall = ''
    install -Dm644 ${src}/LICENSE "$out/share/licenses/omasnap/LICENSE"
    install -Dm644 ${src}/README.md "$out/share/doc/omasnap/README.md"
  '';

  meta = {
    description = "Native Wayland screenshot and annotation overlay for Hyprland";
    homepage = "https://github.com/omacom/omasnap";
    license = with lib.licenses; [
      mit
      ofl
    ];
    mainProgram = "omasnap";
    platforms = lib.platforms.linux;
  };
}
