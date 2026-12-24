{
  lib,
  makeWrapper,
  patch,
  stdenvNoCC,
  source,
  runtimeDependencies ? [ ],
}:
stdenvNoCC.mkDerivation {
  pname = "omarchy-runtime";
  version = lib.strings.fileContents "${source}/version";

  # Quattro's source layout is the portable boundary. Arch's installer,
  # migration, test, and packaging machinery is deliberately not copied.
  dontUnpack = true;

  nativeBuildInputs = [
    makeWrapper
    patch
  ];

  installPhase = ''
    mkdir -p "$out/share/omarchy"
    cp -r "${source}/default" "$out/share/omarchy/default"
    cp -r "${source}/shell" "$out/share/omarchy/shell"
    chmod -R u+w "$out/share/omarchy/shell"
    # Qt 6.12 adds a QtQuick.Color singleton that shadows qs.Commons' Color,
    # so the pinned shell reads its palette as undefined. Qualify every
    # palette reference, matching upstream commit b83d3df08405.
    patch -p1 -d "$out/share/omarchy" < ${./patches/qt612-color-qualify.patch}
    cp -r "${source}/themes" "$out/share/omarchy/themes"
    cp -r "${source}/config" "$out/share/omarchy/config"
    cp -r "${source}/bin" "$out/share/omarchy/bin"
    cp "${source}/icon.png" "$out/share/omarchy/icon.png"
    cp "${source}/version" "$out/share/omarchy/version"
    chmod -R u+w "$out/share/omarchy/bin"
    chmod u+w "$out/share/omarchy/default/hypr" "$out/share/omarchy/default/hypr/autostart.lua"
    cp ${./autostart.lua} "$out/share/omarchy/default/hypr/autostart.lua"

    chmod u+w "$out/share/omarchy/shell/services" "$out/share/omarchy/shell/services/PluginRegistry.qml"
    substituteInPlace "$out/share/omarchy/shell/services/PluginRegistry.qml" \
      --replace-fail 'find \"$dir\" -mindepth 2' 'find -L \"$dir\" -mindepth 2'

    # Nix wraps gpu-screen-recorder, so its command line starts with a store
    # path and never matches upstream's anchored "^gpu-screen-recorder".
    chmod u+w "$out/share/omarchy/default/omarchy" "$out/share/omarchy/default/omarchy/omarchy-menu.jsonc" \
      "$out/share/omarchy/shell/plugins/bar/indicators" "$out/share/omarchy/shell/plugins/bar/indicators/ScreenRecording.qml"
    substituteInPlace \
      "$out/share/omarchy/bin/omarchy-capture-screenrecording" \
      "$out/share/omarchy/default/omarchy/omarchy-menu.jsonc" \
      "$out/share/omarchy/shell/plugins/bar/indicators/ScreenRecording.qml" \
      --replace-fail '^gpu-screen-recorder' '(^|/)gpu-screen-recorder( |$)'

    # The systemd user manager PATH lacks the runtime bin, so reminder units
    # inherit the caller's PATH to find the notification helpers.
    substituteInPlace "$out/share/omarchy/bin/omarchy-reminder" \
      --replace-fail 'systemd-run --user --quiet --collect --on-active' 'systemd-run --user --quiet --collect --setenv=PATH="$PATH" --on-active'

    # Hyprland launches the screensaver terminal with the legacy bin first on
    # PATH, so run the runtime's screensaver script by absolute path. hyprctl
    # joins its arguments, so the classic exec fallback must pass one string.
    # The screensaver opens one terminal per monitor in turn and closes when it
    # loses focus, so it always uses Quattro's fast-starting default, foot.
    substituteInPlace "$out/share/omarchy/bin/omarchy-launch-screensaver" \
      --replace-fail '-e omarchy-screensaver' '-e "$OMARCHY_PATH/bin/omarchy-screensaver"' \
      --replace-fail 'hyprctl dispatch exec -- bash -lc "$command"' 'hyprctl dispatch exec "$command"' \
      --replace-fail 'terminal=$(xdg-terminal-exec --print-id)' 'terminal=foot.desktop'

    # Upstream intentionally relies on Arch's ambient PATH. Keep the source
    # scripts unchanged, but make the shell entrypoint, IPC client, and restart
    # helper resolve their Nix-provided executables deterministically. The
    # runtime tree remains immutable; writable state stays under ~/.config and
    # ~/.local as it does upstream.
    for script in omarchy-launch-shell omarchy-shell omarchy-restart-shell; do
      mv "$out/share/omarchy/bin/$script" "$out/share/omarchy/bin/$script.upstream"
      makeWrapper "$out/share/omarchy/bin/$script.upstream" "$out/share/omarchy/bin/$script" \
        --prefix PATH : "$out/share/omarchy/bin" \
        --prefix PATH : "${lib.makeBinPath runtimeDependencies}"
    done
  '';
}
