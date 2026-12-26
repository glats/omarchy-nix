{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  libxkbcommon,
  fontconfig,
}:

# Omarchy's native screensaver: one wlr-layer-shell surface per output, drawn
# with ttfx. Arch installs the binary as
# /usr/lib/omarchy-screensaver/omarchy-screensaver for the session's
# omarchy-launch-screensaver to exec, so keep that layout beside bin/.
rustPlatform.buildRustPackage rec {
  pname = "omarchy-screensaver";
  version = "1.3.1";

  src = fetchFromGitHub {
    owner = "omacom";
    repo = "omarchy-screensaver";
    tag = "v${version}";
    hash = "sha256-9uvcYUXPExFEUZq2VdvSZz6n2foqiPqyD9CMphgBCTw=";
  };

  # Cargo.lock pins ttfx to a git tag; importCargoLock fetches it from there,
  # so the whole dependency set stays locked.
  cargoLock = {
    lockFile = "${src}/Cargo.lock";
    outputHashes."ttfx-0.5.1" = "sha256-/cECljrthspJsg6fgWMm4QIv8V3FJLuP/pbZoRKFVAc=";
  };

  nativeBuildInputs = [ pkg-config ];

  buildInputs = [
    libxkbcommon
    fontconfig
  ];

  # The overlay resolves its monospace face by running fc-match from PATH. The
  # binary is exec'd from a shell that does not carry one, so bake the path.
  postPatch = ''
    substituteInPlace src/raster.rs \
      --replace-fail 'Command::new("fc-match")' 'Command::new("${fontconfig}/bin/fc-match")'
  '';

  # Only the screensaver binary ships; the benches and tests do not.
  cargoBuildFlags = [
    "--bin"
    "omarchy-launch-screensaver"
  ];

  doCheck = false;

  postInstall = ''
    install -Dm755 "$out/bin/omarchy-launch-screensaver" \
      "$out/lib/omarchy-screensaver/omarchy-screensaver"
    # Arch installs the binary only under /usr/lib for the launcher to exec. A
    # bin/ copy would shadow the session's omarchy-launch-screensaver, which is
    # what honours the screensaver-off toggle and force, so drop it.
    rm -r "$out/bin"
    install -Dm644 ${src}/LICENSE "$out/share/licenses/omarchy-screensaver/LICENSE"
    install -Dm644 ${src}/README.md "$out/share/doc/omarchy-screensaver/README.md"
  '';

  meta = {
    description = "Native Wayland screensaver for Omarchy";
    homepage = "https://github.com/omacom/omarchy-screensaver";
    license = lib.licenses.mit;
    mainProgram = "omarchy-launch-screensaver";
    platforms = lib.platforms.linux;
  };
}
