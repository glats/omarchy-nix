{
  pkgs,
  homeManagerLib,
  inputs,
}:
let
  runtime = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omarchy-runtime;
  eval =
    extra:
    (homeManagerLib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        (
          { lib, ... }:
          {
            options.omarchy = (import ../config.nix lib).omarchyOptions;
            config = {
              home.username = "lua-test";
              home.homeDirectory = "/home/lua-test";
              home.stateVersion = "26.05";
              omarchy.quattro.enable = true;
              wayland.windowManager.hyprland.configType = "lua";
            };
          }
        )
        (import ../modules/home-manager/hyprland-lua.nix inputs)
        extra
      ];
    }).config.xdg.configFile;
  defaults = eval { };
  userMonitors = pkgs.writeText "monitors.lua" ''
    hl.env("GDK_SCALE", "1")
  '';
  overridden = eval { xdg.configFile."hypr/monitors.lua".source = userMonitors; };
  fromRuntime =
    name:
    toString defaults."hypr/${name}.lua".source == "${runtime}/share/omarchy/config/hypr/${name}.lua";
in
assert builtins.all fromRuntime [
  "hyprland"
  "monitors"
  "input"
  "bindings"
  "looknfeel"
  "autostart"
];
assert toString overridden."hypr/monitors.lua".source == toString userMonitors;
pkgs.runCommand "quattro-lua" { } ''
    a=${runtime}/share/omarchy/default/hypr/autostart.lua
    for command in omarchy-provision-first-run omarchy-launch-shell; do
      if grep -qF "$command" "$a"; then
        echo "Unexpected Lua autostart: $command" >&2
        exit 1
      fi
    done
    grep -qF omarchy-hyprland-monitor-watch "$a"

    # The launcher execs the packaged layer-shell overlay, not an Arch path and
    # not the terminal substitute's script.
    l=${runtime}/share/omarchy/bin/omarchy-launch-screensaver.upstream
    grep -qF -- 'lib/omarchy-screensaver/omarchy-screensaver' "$l" || {
      echo "Launcher does not exec the packaged screensaver" >&2
      exit 1
    }
    if grep -qF '/usr/lib/omarchy-screensaver' "$l"; then
      echo "Launcher still execs the Arch path" >&2
      exit 1
    fi
    # The lock command kills the screensaver before locking, and it matched
    # Arch's path; it has to match the store binary the session runs, or the
    # overlay survives the lock with the cursor still hidden.
    lock=${runtime}/share/omarchy/bin/omarchy-system-lock
    grep -qF "screensaver='[/]omarchy-screensaver'" "$lock" || {
      echo "Lock command does not match the packaged screensaver" >&2
      exit 1
    }
    # omarchy-toggle-enabled and omarchy-shell are what the overlay checks for
    # the toggle and the lock, and they live in this tree.
    grep -qF 'share/omarchy/bin' "${runtime}/share/omarchy/bin/omarchy-launch-screensaver" || {
      echo "Launcher wrapper lacks the runtime bin on PATH" >&2
      exit 1
    }
    # The overlay is a layer surface, so the terminal's toplevel rules are gone.
    if grep -qF 'o.window("org.omarchy.screensaver"' "${runtime}/share/omarchy/default/hypr/apps/system.lua"; then
      echo "Terminal screensaver window rules survived the retirement" >&2
      exit 1
    fi

    # The idle service runs screensaver.py to own org.freedesktop.ScreenSaver for
    # app inhibits (video, calls). It imports PyGObject and the Gio/GLibUnix
    # typelibs, so a bare interpreter exits before owning the name.
    idle=${runtime}/share/omarchy/shell/plugins/services/idle
    if grep -qF '"/usr/bin/python3"' "$idle/Service.qml"; then
      echo "Idle service still runs the helper with /usr/bin/python3" >&2
      exit 1
    fi
    py=$(grep -o '"/nix/store/[^"]*/bin/python3"' "$idle/Service.qml" | tr -d '"' | head -n1)
    test -n "$py" || { echo "Idle service has no wrapped interpreter" >&2; exit 1; }
    env -i "$py" -c '
  import gi
  gi.require_version("Gio", "2.0")
  gi.require_version("GLibUnix", "2.0")
  from gi.repository import Gio, GLibUnix
  ' || { echo "Idle helper interpreter cannot import its bindings" >&2; exit 1; }

    launcher_bin=${runtime}/share/omarchy/bin
    mkdir -p "$TMPDIR/file-launcher-test"
    printf '#!%s\nexec "$@"\n' '${pkgs.runtimeShell}' > "$TMPDIR/file-launcher-test/setsid"
    printf '#!%s\nprintf "%%s\\n" "$@"\n' '${pkgs.runtimeShell}' > "$TMPDIR/file-launcher-test/uwsm-app"
    printf '#!%s\nprintf "/tmp/project with spaces\\n"\n' '${pkgs.runtimeShell}' > "$TMPDIR/file-launcher-test/omarchy-cmd-terminal-cwd"
    chmod +x "$TMPDIR/file-launcher-test/"*
    (
      export PATH="$TMPDIR/file-launcher-test:$PATH"
      test "$("$launcher_bin/omarchy-launch-files")" = "$(printf '%s\n' -- folio)"
      test "$("$launcher_bin/omarchy-launch-files-cwd")" = "$(printf '%s\n' -- folio '/tmp/project with spaces')"
    )

    # bin/omarchy-shell talks to the running shell over its socket with socat
    # and only recognises socat's own connect error, so a missing socat is
    # reported as "omarchy-shell is not responding" and every bar, dock and
    # exec-form bind fails. The wrapper must carry it, along with the two
    # commands the autostart and the QR capture call.
    shell=${runtime}/share/omarchy/bin/omarchy-shell
    runtime_path=$(grep -o '/nix/store/[^":]*/bin' "$shell" | tr '\n' ':')
    test -n "$runtime_path" || { echo "omarchy-shell wrapper carries no PATH" >&2; exit 1; }
    for cmd in socat wl-clip-persist zbarimg; do
      PATH=$runtime_path command -v "$cmd" >/dev/null || {
        echo "runtime PATH cannot resolve $cmd" >&2
        exit 1
      }
    done

    touch "$out"
''
