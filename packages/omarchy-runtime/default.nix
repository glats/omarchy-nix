{
  lib,
  makeWrapper,
  dconf,
  glib,
  gsettings-desktop-schemas,
  python3,
  stdenvNoCC,
  source,
  omarchy-screensaver,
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
    cp "${source}/icon.txt" "$out/share/omarchy/icon.txt"
    cp "${source}/logo.txt" "$out/share/omarchy/logo.txt"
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
    for script in omarchy-setup-keyboard omarchy-setup-input; do
      substituteInPlace "$out/share/omarchy/bin/$script" \
        --replace-fail '/usr/bin/python3' '${python3Env}/bin/python3'
    done
    substituteInPlace "$out/share/omarchy/default/input-methods/typing_setup.py" \
      --replace-fail '"/usr/bin/python3"' '"${python3Env}/bin/python3"'

    substituteInPlace "$out/share/omarchy/bin/omarchy-setup-input" \
      --replace-fail 'omarchy-pkg-add "''${packages[@]}"' ':'

    # The idle service stops the screensaver, the lock command kills it before
    # locking, and omarchy-debug-idle reports whether it runs, all by matching
    # Arch's /usr/lib path. The packaged overlay runs from the store, so match
    # its name instead; the leading [/] keeps the pattern from matching the
    # launcher and keeps pkill from matching itself.
    for file in \
      "$out/share/omarchy/shell/plugins/services/idle/Service.qml" \
      "$out/share/omarchy/bin/omarchy-debug-idle" \
      "$out/share/omarchy/bin/omarchy-system-lock"; do
      substituteInPlace "$file" \
        --replace-fail '[/]usr/lib/omarchy-screensaver/omarchy-screensaver' '[/]omarchy-screensaver'
    done

    # 4.6.3's launcher execs the Arch package under /usr/lib, which NixOS does
    # not have. Point it at the packaged overlay, and wrap it the way the other
    # entrypoints are: the overlay looks up omarchy-toggle-enabled and
    # omarchy-shell for the toggle and lock checks, and those live in this tree.
    substituteInPlace "$out/share/omarchy/bin/omarchy-launch-signal" \
      --replace-fail 'elif [[ -x /usr/bin/signal-desktop ]]; then
      exec setsid uwsm-app -- /usr/bin/signal-desktop
    else
      exec omarchy-launch-floating-terminal-with-presentation omarchy-install-service-signal' 'elif command -v signal-desktop >/dev/null; then
      exec setsid uwsm-app -- signal-desktop
    else
      printf "Signal is not installed.\\n" >&2
      exit 1'

    substituteInPlace "$out/share/omarchy/bin/omarchy-launch-spotify" \
      --replace-fail 'if [[ -x /usr/bin/spotify ]]; then
      exec omarchy-launch-or-focus spotify "uwsm-app -- /usr/bin/spotify"' 'if command -v spotify >/dev/null; then
      exec omarchy-launch-or-focus spotify "uwsm-app -- spotify"'
    substituteInPlace "$out/share/omarchy/bin/omarchy-launch-screensaver" \
      --replace-fail '/usr/lib/omarchy-screensaver/omarchy-screensaver' '${omarchy-screensaver}/lib/omarchy-screensaver/omarchy-screensaver'
    mv "$out/share/omarchy/bin/omarchy-launch-screensaver" "$out/share/omarchy/bin/omarchy-launch-screensaver.upstream"
    makeWrapper "$out/share/omarchy/bin/omarchy-launch-screensaver.upstream" "$out/share/omarchy/bin/omarchy-launch-screensaver" \
      --prefix PATH : "$out/share/omarchy/bin"

    # Upstream's capture command is a shim for omasnap, the packaged overlay.
    # Wrap it so the shim, and the overlay it execs, resolve omasnap and the
    # runtime's own notification and i18n helpers without the caller's PATH.
    mv "$out/share/omarchy/bin/omarchy-capture-screenshot" "$out/share/omarchy/bin/omarchy-capture-screenshot.upstream"
    makeWrapper "$out/share/omarchy/bin/omarchy-capture-screenshot.upstream" "$out/share/omarchy/bin/omarchy-capture-screenshot" \
      --prefix PATH : "$out/share/omarchy/bin" \
      --prefix PATH : "${lib.makeBinPath [ omasnap ]}"

    # A theme copied out of an immutable tree keeps that tree's modes, so a
    # directory in it arrives 0555 and the next switch's `rm -rf` cannot empty
    # it. The switch then leaves the old theme in place and still reports
    # success. Both staging and the swap remove a tree that may have come from
    # the store, so hand each one back to its owner first.
    substituteInPlace "$out/share/omarchy/bin/omarchy-theme-set" \
      --replace-fail 'rm -rf "$NEXT_THEME_PATH"' \
      'chmod -R u+w "$NEXT_THEME_PATH" 2>/dev/null || true
    rm -rf "$NEXT_THEME_PATH"' \
      --replace-fail 'rm -rf "$CURRENT_THEME_PATH"' \
      'chmod -R u+w "$CURRENT_THEME_PATH" 2>/dev/null || true
    rm -rf "$CURRENT_THEME_PATH" || exit 1' \
      --replace-fail 'cp -r "$OMARCHY_THEMES_PATH/$THEME_NAME/"*' 'cp -rL "$OMARCHY_THEMES_PATH/$THEME_NAME/"*' \
      --replace-fail 'omarchy-theme-set-templates' 'chmod -R u+w "$NEXT_THEME_PATH" || exit 1
    omarchy-theme-set-templates || exit 1' \
      --replace-fail 'INSTALLED_THEME_DENIED=(alacritty.toml foot.ini ghostty.conf kitty.conf vscode.json)' \
        'INSTALLED_THEME_DENIED=(alacritty.toml foot.ini ghostty.conf kitty.conf tmux.conf vscode.json)' \
      --replace-fail '  omarchy-theme-set-browser' "" \
      --replace-fail '  omarchy-theme-set-splash' ""

    substituteInPlace "$out/share/omarchy/bin/omarchy-theme-set-vscode" \
      --replace-fail '  omarchy-cmd-present "$editor_cmd" || return 0

      local theme_name=""' '  omarchy-cmd-present "$editor_cmd" || return 0

      if [[ -L $settings_path ]]; then
        local settings_target
        settings_target=$(readlink -f "$settings_path" 2>/dev/null || true)
        if [[ $settings_target == ${builtins.storeDir}/* ]]; then
          return 0
        fi
      fi

      local theme_name=""'

    substituteInPlace "$out/share/omarchy/bin/omarchy-theme-set-tmux" \
      --replace-fail 'signal_tmux_panes
    queue_refresh_tmux_clients' 'signal_tmux_panes
    if [[ -f "$CURRENT_THEME_PATH/tmux.conf" ]]; then
      queue_tmux_command source-file "$CURRENT_THEME_PATH/tmux.conf"
    fi
    queue_refresh_tmux_clients'

    substituteInPlace "$out/share/omarchy/shell/plugins/lock/Service.qml" \
      --replace-fail 'command -v fprintd-list >/dev/null 2>&1; then LC_ALL=C fprintd-list' \
        'command -v fprintd-list >/dev/null 2>&1 && ! omarchy-hw-laptop-closed; then LC_ALL=C fprintd-list' \
      --replace-fail '    resumeFingerprint()' \
        '    if (lockRequested && fingerprintPaused && typeof root.refreshFingerprintStatus === "function") root.refreshFingerprintStatus()
        resumeFingerprint()' \
      --replace-fail '      root.knownScreenCount = screens' \
        '      root.knownScreenCount = screens
          if (root.lockRequested) root.refreshFingerprintStatus()'

    substituteInPlace "$out/share/omarchy/shell/Commons/Color.qml" \
      --replace-fail 'warning = nextWarning' 'warning = named.warning || nextWarning'

    substituteInPlace "$out/share/omarchy/bin/omarchy-theme-color" \
      --replace-fail '  THEME_COLORS[cursor]="''${THEME_COLORS[bright_foreground]}"' \
        '  [[ ''${THEME_COLORS[cursor]} ]] || THEME_COLORS[cursor]="''${THEME_COLORS[bright_foreground]}"'

    cp ${./overrides/omarchy-theme-set-gnome} "$out/share/omarchy/bin/omarchy-theme-set-gnome.upstream"
    chmod +x "$out/share/omarchy/bin/omarchy-theme-set-gnome.upstream"
    rm "$out/share/omarchy/bin/omarchy-theme-set-gnome"
    makeWrapper "$out/share/omarchy/bin/omarchy-theme-set-gnome.upstream" "$out/share/omarchy/bin/omarchy-theme-set-gnome" \
      --prefix PATH : "${
        lib.makeBinPath [
          dconf
          glib
        ]
      }" \
      --prefix XDG_DATA_DIRS : "${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}"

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
