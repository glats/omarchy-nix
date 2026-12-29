{
  pkgs,
  lib,
  inputs,
}:

# Switches a throwaway HOME through glats, a dark theme, a light theme and back
# the way the theme picker does, with no session behind it. What it pins:
#
#   * A theme directory that came from the Nix store keeps that tree's modes:
#     its files are 0444 and its directories 0555. `rm -rf` only needs write
#     permission on the directory being emptied, so the files go; a 0555
#     *subdirectory* does not. Before packages/omarchy-runtime gave a staged
#     tree its owner's writable bit back, the next switch deleted what it could,
#     failed on the rest, still exited 0 and left a half-emptied theme directory
#     behind while writing the new theme's name. Every later app then read a
#     palette that was partly the old theme's or missing entirely.
#   * Every switch lands: the name, the palette, and the three files the shell,
#     the compositor and the terminal read all belong to the theme asked for.
#   * A light theme reports mode = "light" and a dark one "dark", which is what
#     the GTK, Qt and app theme setters branch on.
#
# The stubs never reach a session: the bus address and runtime dir are isolated.
# An empty call record proves the headless switch did not invoke those commands.
let
  runtime = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omarchy-runtime;
  themeConfig = import ../modules/home-manager/lib/quattro-theme-config.nix { inherit pkgs lib; };
  reset = themeConfig.resetScript { themeName = "glats"; };

  # glats as a theme directory that came from the store: a palette and a
  # backgrounds/ subdirectory, 0555/0444 throughout, exactly what a packaged
  # theme and a recursive Home Manager file tree both look like.
  glats = pkgs.runCommand "quattro-store-theme" { } ''
    theme="$out/share/omarchy/themes/glats"
    mkdir -p "$theme/backgrounds"
    cat >"$theme/colors.toml" <<'EOF'
    mode = "dark"

    accent = "#1a8fff"
    selection = "#505050"
    muted = "#767676"

    background = "#000000"
    dark_background = "#000000"
    darker_background = "#000000"
    lighter_background = "#1a1a1a"

    foreground = "#e0e0e0"
    dark_foreground = "#767676"
    light_foreground = "#a0a0a0"
    bright_foreground = "#ffffff"

    red = "#f2201f"
    yellow = "#fffd00"
    orange = "#ff8800"
    green = "#23fd00"
    cyan = "#14ffff"
    blue = "#1a8fff"
    magenta = "#fd28ff"
    brown = "#ff6600"

    bright_red = "#ff8800"
    bright_yellow = "#fffd00"
    bright_green = "#23fd00"
    bright_cyan = "#14ffff"
    bright_blue = "#1a8fff"
    bright_magenta = "#fd28ff"
    EOF

    printf 'not a real image\n' >"$theme/backgrounds/0-black.png"

    chmod 444 "$theme/colors.toml" "$theme/backgrounds/0-black.png"
    chmod 555 "$theme/backgrounds" "$theme"
  '';

  vscodeSettings = pkgs.writeText "vscode-settings.json" "{\n}\n";

  stubs = pkgs.runCommand "quattro-theme-stubs" { } ''
    mkdir -p "$out/bin"
    for command in hyprctl omarchy-shell gsettings dconf owe systemctl notify-send code; do
      cat >"$out/bin/$command" <<EOF
    #!/bin/sh
    printf '%s %s\n' '$command' "\$*" >>"\$HOME/calls.log"
    exit 0
    EOF
      chmod +x "$out/bin/$command"
    done
  '';

  toolPath = lib.makeBinPath [
    pkgs.bash
    pkgs.coreutils
    pkgs.findutils
    pkgs.gawk
    pkgs.gnugrep
    pkgs.gnused
    pkgs.jq
    pkgs.util-linux
  ];
in
pkgs.runCommand "quattro-theme-switch" { nativeBuildInputs = [ pkgs.bash ]; } ''
    set -euo pipefail

    export HOME=$(mktemp -d)
    export PATH=${stubs}/bin:${runtime}/share/omarchy/bin:${toolPath}
    export OMARCHY_PATH=${runtime}/share/omarchy
    # The runtime's own tree: the themes carry colours and no stills, so the
    # read-only backgrounds/ below is the only one in play. This is also the
    # layout omarchy-runtime installs, which is what the switch reads by default.
    export OMARCHY_PACKAGED_THEMES_PATH=${runtime}/share/omarchy/themes
    export OMARCHY_THEME_HEADLESS=1
    export XDG_RUNTIME_DIR="$HOME/run"
    mkdir -m 700 "$XDG_RUNTIME_DIR"
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/test-bus"
    unset HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY

    state="$HOME/.local/state/omarchy/current"
    theme_dir="$state/theme"
    fail() {
      echo "FAIL: $*" >&2
      exit 1
    }

    # A theme of the user's own that came from the store, with the store's modes.
    mkdir -p "$HOME/.config/omarchy/themes"
    cp -r ${glats}/share/omarchy/themes/glats "$HOME/.config/omarchy/themes/glats"
    [[ $(stat -c '%a' "$HOME/.config/omarchy/themes/glats/backgrounds") == 555 ]] ||
      fail "the fixture is not read-only; it would not exercise the removal"

    switch() {
      local name="$1" expect_mode="$2" expect_background="$3"
      omarchy-theme-set "$name" >"$HOME/switch-$name.log" 2>&1 ||
        fail "switching to $name exited non-zero:
  $(cat "$HOME/switch-$name.log")"
      [[ $(cat "$state/theme.name") == "$name" ]] ||
        fail "theme.name is $(cat "$state/theme.name") after switching to $name"
      [[ -f $theme_dir/colors.toml ]] || fail "$name left no colors.toml"
      grep -qxF "background = \"$expect_background\"" "$theme_dir/colors.toml" ||
        fail "$name's colors.toml does not hold its own background:
  $(cat "$theme_dir/colors.toml")"
      grep -qxF "mode = \"$expect_mode\"" "$theme_dir/colors.toml" ||
        fail "$name's colors.toml does not report $expect_mode"
      # What the shell, the compositor and the terminal read is rendered from the
      # theme that is in place, not left over from the one before it.
      for file in hyprland.lua shell.toml foot.ini ghostty.conf; do
        [[ -f $theme_dir/$file ]] || fail "$name generated no $file"
      done
    }

    switch glats dark '#000000'
    [[ -w $theme_dir/backgrounds && -w $theme_dir/backgrounds/0-black.png ]] ||
      fail "the staged theme is still read-only"
    chmod u-w "$theme_dir/backgrounds"

    switch tokyo-night dark '#1a1b26'
    switch catppuccin-latte light '#eff1f5'
    ${reset}/bin/omarchy-theme-reset
    [[ -f $state/background ]] || fail "reset left a dangling wallpaper link"

    # Back on glats, from a store tree that had to be reclaimed twice.
    [[ $(cat "$state/theme.name") == glats ]] || fail "the last switch did not land on glats"
    [[ -f $theme_dir/backgrounds/0-black.png ]] ||
      fail "glats came back without its own background"

    # Headless is what keeps this off the session: the switch stages, renders and
    # swaps the theme without asking the shell, the compositor, the bus or the
    # service manager to do anything, so nothing may be recorded.
    [[ ! -s $HOME/calls.log ]] ||
      fail "a session command ran: $(cat "$HOME/calls.log")"

    [[ -z $(find "$state" -maxdepth 1 -name 'next-theme' -print -quit) ]] ||
      fail "the staging directory survived the last switch"

    mkdir -p "$HOME/.config/Code/User"
    ln -s ${vscodeSettings} "$HOME/.config/Code/User/settings.json"
    printf '{"type":"dark"}\n' >"$state/theme/vscode-theme.json"
    omarchy-theme-set-vscode 2>"$HOME/vscode.log" ||
      fail "omarchy-theme-set-vscode failed:
  $(cat "$HOME/vscode.log")"
    [[ $(readlink -f "$HOME/.config/Code/User/settings.json") == ${vscodeSettings} ]] ||
      fail "the vscode retint replaced a store-linked settings.json"
    ! grep -q 'workbench.colorTheme' "$HOME/.config/Code/User/settings.json" ||
      fail "the vscode retint edited a store-linked settings.json"
    [[ ! -s $HOME/vscode.log ]] ||
      fail "the vscode retint logged an error: $(cat "$HOME/vscode.log")"
    rm "$HOME/.config/Code/User/settings.json"
    printf '{\n  "workbench.colorTheme": "Old"\n}\n' >"$HOME/.config/Code/User/settings.json"
    omarchy-theme-set-vscode 2>"$HOME/vscode-writable.log" ||
      fail "omarchy-theme-set-vscode failed for a writable settings.json:
  $(cat "$HOME/vscode-writable.log")"
    grep -q '"workbench.colorTheme": "Omarchy"' "$HOME/.config/Code/User/settings.json" ||
      fail "the retint did not update a writable settings.json:
  $(cat "$HOME/.config/Code/User/settings.json")"
    [[ ! -s $HOME/vscode-writable.log ]] ||
      fail "the vscode retint logged an error: $(cat "$HOME/vscode-writable.log")"

    touch "$out"
''
