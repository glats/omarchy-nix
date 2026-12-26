{
  lib,
  makeWrapper,
  python3,
  stdenvNoCC,
  source,
  omasnap,
  runtimeDependencies ? [ ],
}:
let
  # The idle service's D-Bus ScreenSaver helper imports PyGObject and the Gio
  # and GLibUnix typelibs, which plain python3 does not carry.
  python3Env = python3.withPackages (ps: [ ps.pygobject3 ]);
in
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

    # 4.6.3's own scripts hardcode Arch's /usr/bin/python3, which NixOS does not
    # have, so the agents panel's collectors (omarchy-agent-usage-*,
    # omarchy-agent-account-state) and every other Python helper died on exec.
    # Point all of them at the interpreter this package was built with; their
    # imports are the standard library, plus PyGObject for the three that use gi.
    patchShebangs --build "$out/share/omarchy/bin"
    for script in "$out/share/omarchy"/bin/*; do
      case $(head -1 "$script") in
        "#!/usr/bin/python3" | "#!/usr/bin/env python3")
          substituteInPlace "$script" --replace-fail "$(head -1 "$script")" "#!${python3Env}/bin/python3"
          ;;
      esac
    done

    # The idle service reads its D-Bus ScreenSaver helper from /usr/bin/python3,
    # which NixOS does not have, so run the interpreter this package was built
    # with, carrying the bindings that helper imports. Otherwise it exits with
    # ModuleNotFoundError before it can own org.freedesktop.ScreenSaver, and app
    # inhibits (video, calls) never reach the idle service.
    substituteInPlace "$out/share/omarchy/shell/plugins/services/idle/Service.qml" \
      --replace-fail '"/usr/bin/python3"' '"${python3Env}/bin/python3"'

    # The idle service stops the screensaver by matching the program it ran.
    substituteInPlace "$out/share/omarchy/shell/plugins/services/idle/Service.qml" \
      --replace-fail '[/]usr/lib/omarchy-screensaver/omarchy-screensaver' '[/]omarchy-screensaver'

    # 4.6.3 hands the screensaver to an Arch package under /usr/lib, which
    # NixOS does not have, and deleted the foot config its launcher opens.
    cp ${./overrides/omarchy-screensaver} "$out/share/omarchy/bin/omarchy-screensaver"
    cp ${./overrides/omarchy-launch-screensaver} "$out/share/omarchy/bin/omarchy-launch-screensaver"
    chmod +x "$out/share/omarchy/bin/omarchy-screensaver" "$out/share/omarchy/bin/omarchy-launch-screensaver"
    mkdir -p "$out/share/omarchy/default/foot"
    cp ${./overrides/foot.ini} "$out/share/omarchy/default/foot/screensaver.ini"

    # Upstream dropped the screensaver's window rules together with the
    # terminal launcher this fork still runs, whose windows are ordinary
    # toplevels. Without them it opens as a normal window under the bar, so
    # put upstream's rules back for the class the launcher sets.
    cat ${./overrides/screensaver.lua} >> "$out/share/omarchy/default/hypr/apps/system.lua"

    # Hyprland launches the screensaver terminal with the legacy bin first on
    # PATH, so run the runtime's screensaver script by absolute path. hyprctl
    # joins its arguments, so the classic exec fallback must pass one string.
    # The screensaver opens one terminal per monitor in turn and closes when it
    # loses focus, so it always uses Quattro's fast-starting default, foot.
    substituteInPlace "$out/share/omarchy/bin/omarchy-launch-screensaver" \
      --replace-fail '-e omarchy-screensaver' '-e "$OMARCHY_PATH/bin/omarchy-screensaver"' \
      --replace-fail 'hyprctl dispatch exec -- bash -lc "$command"' 'hyprctl dispatch exec "$command"' \
      --replace-fail 'terminal=$(xdg-terminal-exec --print-id)' 'terminal=foot.desktop'

    # Upstream's capture command is a shim for omasnap, the packaged overlay.
    # Wrap it so the shim, and the overlay it execs, resolve omasnap and the
    # runtime's own notification and i18n helpers without the caller's PATH.
    mv "$out/share/omarchy/bin/omarchy-capture-screenshot" "$out/share/omarchy/bin/omarchy-capture-screenshot.upstream"
    makeWrapper "$out/share/omarchy/bin/omarchy-capture-screenshot.upstream" "$out/share/omarchy/bin/omarchy-capture-screenshot" \
      --prefix PATH : "$out/share/omarchy/bin" \
      --prefix PATH : "${lib.makeBinPath [ omasnap ]}"

    # Upstream's file manager is the Arch package `folio`; nixpkgs' `folio` is a
    # markdown notes app, so SUPER+SHIFT+F opened nothing. Open nautilus, which
    # the profile ships, from both the plain and the cwd launcher.
    cp ${./overrides/omarchy-launch-files} "$out/share/omarchy/bin/omarchy-launch-files"
    cp ${./overrides/omarchy-launch-files-cwd} "$out/share/omarchy/bin/omarchy-launch-files-cwd"
    chmod +x "$out/share/omarchy/bin/omarchy-launch-files" \
      "$out/share/omarchy/bin/omarchy-launch-files-cwd"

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
