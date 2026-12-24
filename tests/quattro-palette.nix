{ pkgs, inputs }:
let
  system = pkgs.stdenv.hostPlatform.system;
  runtime = inputs.self.packages.${system}.omarchy-runtime;
  quickshell = inputs.quickshell.packages.${system}.default;
in
pkgs.runCommand "quattro-palette" { } ''
    unqualified=$(grep -rnE '(^|[^A-Za-z0-9_.])Color\.' ${runtime}/share/omarchy/shell --include='*.qml' | grep -vE ':[0-9]+: *//' || true)
    if [ -n "$unqualified" ]; then
      echo "unqualified Color references resolve to QtQuick.Color, not qs.Commons:" >&2
      echo "$unqualified" >&2
      exit 1
    fi

    mkdir -p "$out" home xtmp
    cp -r ${runtime}/share/omarchy/shell .
    chmod -R u+w shell
    cat > shell/palette-probe.qml <<'QML'
  import QtQuick
  import Quickshell
  import qs.Ui

  ShellRoot {
    Component.onCompleted: {
      var field = Qt.createQmlObject('import QtQuick; import qs.Ui; TextField {}', this)
      console.log("PALETTE_PROBE foreground=" + field.foreground)
      Qt.callLater(function() { Qt.quit() })
    }
  }
  QML

    export HOME="$PWD/home"
    export XDG_RUNTIME_DIR="$PWD/xtmp"
    export LC_ALL=C.UTF-8
    export QT_QPA_PLATFORM=offscreen
    export QT_QPA_PLATFORMTHEME=
    export OMARCHY_PATH="$PWD"
    export QS_DISABLE_FILE_WATCHER=1
    export QS_NO_RELOAD_POPUP=1

    ${quickshell}/bin/quickshell -n -p "$PWD/shell/palette-probe.qml" > probe.log 2>&1 || true
    cat probe.log
    grep -q 'PALETTE_PROBE foreground=#cacccc' probe.log
    ! grep -q 'Unable to assign \[undefined\] to QColor' probe.log
    ! grep -q 'TypeError' probe.log
    touch "$out"
''
