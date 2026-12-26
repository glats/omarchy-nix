{
  lib,
  stdenvNoCC,
  fetchzip,
}:

# The stills Omarchy's themes switch between. Arch installs one file per theme
# under /usr/share/omarchy/themes/<theme>/backgrounds, and omarchy-theme-set
# stages them from $OMARCHY_PACKAGED_THEMES_PATH, which is where this package
# points. The git checkout at $OMARCHY_PATH/themes never carries them.
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "omarchy-themes-backgrounds";
  version = "2026.12.25";

  src = fetchzip {
    url = "https://github.com/omacom/omarchy-themes-backgrounds/archive/refs/tags/v${finalAttrs.version}.tar.gz";
    hash = "sha256-8arqXxyaLa55jaL8w9T7l7hVrCfC8q9lhrZNjEzPonM=";
  };

  dontConfigure = true;
  dontBuild = true;

  # The tarball is one directory per theme, each holding that theme's stills.
  # Top-level docs have no directory, so the glob skips them.
  installPhase = ''
    runHook preInstall

    for still in */*; do
      [[ -f $still ]] || continue
      theme=''${still%%/*}
      install -Dm644 "$still" "$out/share/omarchy/themes/$theme/backgrounds/''${still#*/}"
    done

    install -Dm644 LICENSE "$out/share/licenses/omarchy-themes-backgrounds/LICENSE"

    runHook postInstall
  '';

  meta = {
    description = "Background stills for the Omarchy themes";
    homepage = "https://github.com/omacom/omarchy-themes-backgrounds";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
