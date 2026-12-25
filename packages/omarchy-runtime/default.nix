{
  lib,
  makeWrapper,
  patch,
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

  nativeBuildInputs = [
    makeWrapper
    patch
  ];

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

    # Upstream replaced the TTFX screensaver with an Arch package under
    # /usr/lib and deleted the terminal configs it read. NixOS has no such
    # path, so this package vendors the screensaver the session runs today.
    cp ${./screensaver/omarchy-screensaver} "$out/share/omarchy/bin/omarchy-screensaver"
    cp ${./screensaver/omarchy-launch-screensaver} "$out/share/omarchy/bin/omarchy-launch-screensaver"
    mkdir -p "$out/share/omarchy/default/foot"
    cp ${./screensaver/foot.ini} "$out/share/omarchy/default/foot/screensaver.ini"
    chmod +x "$out/share/omarchy/bin/omarchy-screensaver" "$out/share/omarchy/bin/omarchy-launch-screensaver"

    # The idle service stops the screensaver by matching the program it ran.
    substituteInPlace "$out/share/omarchy/shell/plugins/services/idle/Service.qml" \
      --replace-fail '[/]usr/lib/omarchy-screensaver/omarchy-screensaver' '[/]omarchy-screensaver'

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
