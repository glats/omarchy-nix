{
  lib,
  makeWrapper,
  python3,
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

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    mkdir -p "$out/share/omarchy"
    cp -r "${source}/default" "$out/share/omarchy/default"
    cp -r "${source}/shell" "$out/share/omarchy/shell"
    cp -r "${source}/themes" "$out/share/omarchy/themes"
    cp -r "${source}/config" "$out/share/omarchy/config"
    cp -r "${source}/bin" "$out/share/omarchy/bin"
    cp "${source}/icon.png" "$out/share/omarchy/icon.png"
    cp "${source}/version" "$out/share/omarchy/version"
    chmod -R u+w "$out/share/omarchy/bin" "$out/share/omarchy/shell" "$out/share/omarchy/default"

    # 4.6.3's autostart starts a second shell beside the systemd unit and runs
    # Arch first-login provisioning; see the file for what was left out.
    chmod u+w "$out/share/omarchy/default/hypr" "$out/share/omarchy/default/hypr/autostart.lua"
    cp ${./autostart.lua} "$out/share/omarchy/default/hypr/autostart.lua"

    chmod u+w "$out/share/omarchy/shell/services" "$out/share/omarchy/shell/services/PluginRegistry.qml"
    substituteInPlace "$out/share/omarchy/shell/services/PluginRegistry.qml" \
      --replace-fail 'find \"$dir\" -mindepth 2' 'find -L \"$dir\" -mindepth 2'

    # The systemd user manager PATH lacks the runtime bin, so reminder units
    # inherit the caller's PATH to find the notification helpers.
    substituteInPlace "$out/share/omarchy/bin/omarchy-reminder" \
      --replace-fail 'systemd-run --user --quiet --collect --on-active' 'systemd-run --user --quiet --collect --setenv=PATH="$PATH" --on-active'

    # The idle service reads its D-Bus ScreenSaver helper from /usr/bin/python3,
    # which NixOS does not have, so run the interpreter this package was built
    # with.
    substituteInPlace "$out/share/omarchy/shell/plugins/services/idle/Service.qml" \
      --replace-fail '"/usr/bin/python3"' '"${python3}/bin/python3"'

    # The idle service stops the screensaver by matching the program it ran.
    substituteInPlace "$out/share/omarchy/shell/plugins/services/idle/Service.qml" \
      --replace-fail '[/]usr/lib/omarchy-screensaver/omarchy-screensaver' '[/]omarchy-screensaver'

    # 4.6.3's launcher opens the foot config it deleted from the source tree.
    mkdir -p "$out/share/omarchy/default/foot"
    cp ${./overrides/foot.ini} "$out/share/omarchy/default/foot/screensaver.ini"

    # Upstream replaced the screenshot script with a shim for omasnap, an Arch
    # binary that does not exist here. Keep the v3 capture script, which drives
    # 4.6.3's own omarchy-capture-region, grim and the configured editor.
    cp ${./overrides/omarchy-capture-screenshot} "$out/share/omarchy/bin/omarchy-capture-screenshot"
    chmod +x "$out/share/omarchy/bin/omarchy-capture-screenshot"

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
