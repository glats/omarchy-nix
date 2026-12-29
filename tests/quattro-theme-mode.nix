{
  pkgs,
  lib,
  inputs,
}:

# Runs the theme seed and select-once scripts against throwaway homes. Only this
# proves the states a real machine reaches, in order:
#
#   1. a fresh install, where the theme is written as real writable files;
#   2. a rebuild, where the user's own colour edit survives;
#   3. an upgrade from the generation whose theme files were store links;
#   4. a machine whose theme directory is a dotfiles link;
#   5. the first selection, which applies glats and records its name;
#   6. every later activation, which must leave the user's chosen theme alone;
#   7. a migration that keeps the name but lost the theme files the switch
#      reads, which is exactly what de-declaring the old store links leaves.
let
  runtime = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omarchy-runtime;
  theme = import ../modules/home-manager/lib/quattro-theme-glats.nix {
    inherit lib pkgs;
    # The fork's own copy of the consumer's glats palette, which is what the
    # generator renders for this theme.
    palette = (import ../modules/custom-base16-schemes.nix).glats.palette;
    backgrounds = ../config/themes/glats/backgrounds/0-black.png;
    # The shape omarchy.quattro.shell.style lands in when it is declared.
    shellStyle = {
      "shell.toml" = pkgs.writeText "test-shell-style.toml" ''
        [font]
        base-size = 13
      '';
    };
  };
  themeConfig = import ../modules/home-manager/lib/quattro-theme-config.nix { inherit pkgs lib; };
  seed = themeConfig.seedScript {
    files = theme.files;
    themeName = theme.themeName;
    themesPath = "$HOME/.config/omarchy/themes";
  };
  seedCurrent = themeConfig.seedCurrentScript { themeName = theme.themeName; };
  compatLink = themeConfig.compatLinkScript;
  lockTemplate = themeConfig.lockTemplate;
  stubs = pkgs.runCommand "quattro-theme-mode-stubs" { } ''
    mkdir -p "$out/bin"
    for command in hyprctl omarchy-shell gsettings dconf owe systemctl notify-send; do
      printf '#!/bin/sh\nexit 0\n' >"$out/bin/$command"
      chmod +x "$out/bin/$command"
    done
  '';
in
pkgs.runCommand "quattro-theme-mode" { nativeBuildInputs = [ pkgs.bash ]; } ''
  set -euo pipefail

  fail() {
    echo "FAIL: $*" >&2
    exit 1
  }
  themeOf() { echo "$HOME/.config/omarchy/themes/${theme.themeName}"; }
  stateOf() { echo "$HOME/.local/state/omarchy/current"; }

  # 1. Fresh: real files, whatever the umask, and the palette the consumer's
  # config.colorScheme holds.
  export HOME=$(mktemp -d)
  ${seed}
  theme=$(themeOf)
  [[ -f $theme/colors.toml && ! -L $theme/colors.toml && -w $theme/colors.toml ]] ||
    fail "the theme was not seeded as a writable file"
  [[ -f $theme/hyprland.lua ]] || fail "the theme has no hyprland.lua"
  [[ -f $theme/backgrounds/0-glats.png ]] || fail "the theme has no background"
  [[ -f $theme/preview.png ]] || fail "the theme has no preview"
  [[ $(od -An -tx1 -N8 "$theme/preview.png" | tr -d ' \n') == 89504e470d0a1a0a ]] ||
    fail "the theme preview is not a PNG"
  for line in 'background = "#000000"' 'foreground = "#e0e0e0"' 'accent = "#1a8fff"' 'muted = "#767676"' 'red = "#f2201f"'; do
    grep -qxF "$line" "$theme/colors.toml" || fail "the theme lost $line"
  done
  # The keys 4.6.3 needs and the old five-key file could not carry.
  for key in mode selection dark_foreground light_foreground lighter_background bright_foreground brown orange; do
    grep -q "^$key = " "$theme/colors.toml" || fail "the theme is missing $key"
  done

  # 2. A colour the user edited is theirs.
  printf 'accent = "#abcdef"\n' >"$theme/colors.toml"
  rm -f "$theme/preview.png"
  ${seed}
  grep -qxF 'accent = "#abcdef"' "$theme/colors.toml" || fail "seeding overwrote the user's edit"
  [[ -f $theme/preview.png ]] || fail "seeding did not add the preview to an existing theme"

  # 3. A store link from the generation that declared these files is Home
  # Manager's, and yields to the current definition.
  ln -sfn /nix/store/00000000000000000000000000000000-gone/colors.toml "$theme/colors.toml"
  ${seed}
  [[ ! -L $theme/colors.toml ]] || fail "a store link survived seeding"
  grep -qxF 'background = "#000000"' "$theme/colors.toml" || fail "a store link was not reseeded"

  # 4. A linked theme directory is replaced, not written through: the files in
  # it are the user's, but they are not a theme this module can maintain.
  rm -rf "$theme"
  mkdir -p "$HOME/dotfiles/glats"
  ln -s "$HOME/dotfiles/glats" "$theme"
  ${seed}
  [[ ! -L $theme ]] || fail "the theme directory is still a link"
  [[ -f $theme/colors.toml ]] || fail "replacing the link lost the theme"

  # 5. The first selection applies the theme and records the name the switch
  # reads. Headless, so no session is involved.
  export OMARCHY_PATH=${runtime}/share/omarchy
  export PATH=${stubs}/bin:${runtime}/share/omarchy/bin:${
    lib.makeBinPath [
      pkgs.bash
      pkgs.coreutils
      pkgs.findutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.gnused
      pkgs.jq
      pkgs.util-linux
    ]
  }
  unset DBUS_SESSION_BUS_ADDRESS XDG_RUNTIME_DIR HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY DISPLAY
  export OMARCHY_THEME_HEADLESS=1
  ${seedCurrent}
  state=$(stateOf)
  [[ $(cat $state/theme.name) == ${theme.themeName} ]] || fail "the first selection did not record the theme name"
  grep -qxF 'background = "#000000"' "$state/theme/colors.toml" || fail "the first selection staged no palette"
  [[ -f $state/theme/hyprland.lua ]] || fail "the first selection rendered no hyprland.lua"
  [[ -f $state/theme/ghostty.conf ]] || fail "the first selection rendered no terminal theme"
  [[ -f $state/theme/backgrounds/0-glats.png ]] || fail "the first selection staged no background"
  [[ $(od -An -tx1 -N8 "$state/background" | tr -d ' \n') == 89504e470d0a1a0a ]] ||
    fail "the first selection set no readable background"

  # 6. Every later activation leaves what the user picked alone, even when it
  # is a different theme.
  printf 'tokyo-night\n' >"$state/theme.name"
  ${seedCurrent}
  [[ $(cat $state/theme.name) == tokyo-night ]] || fail "a later activation reselected over the user's theme"

  # 7. A declared omarchy.quattro.shell.style reaches the theme the shell reads,
  # since theme mode no longer declares the state file itself.
  grep -qxF 'base-size = 13' "$theme/shell.toml" ||
    fail "the declarative shell style did not reach the theme"

  # 8. The lock template is installed where the renderer looks for user
  # templates, so every theme gets a hyprlock.conf and a host whose hyprlock
  # sources ~/.config/omarchy/current/theme/hyprlock.conf has one to read.
  install -Dm644 ${lockTemplate} "$HOME/.config/omarchy/themed/hyprlock.conf.tpl"
  rm -rf "$state/theme"
  ${seedCurrent}
  [[ -f $state/theme/hyprlock.conf ]] ||
    fail "the theme left hyprlock without a configuration"
  # Every variable must resolve, in one of the two forms hyprlang's parser
  # accepts: rgb(r,g,b) or rgba(r,g,b,a) with decimal channels.
  for variable in color inner_color outer_color font_color placeholder_color check_color; do
    grep -qE "^\\\$$variable = rgbs?a?\\([0-9]+,[0-9]+,[0-9]+" "$state/theme/hyprlock.conf" ||
      fail "hyprlock.conf has no usable \\\$$variable"
    grep -qE "^\\\$$variable = rgb\\([0-9]+,[0-9]+,[0-9]+\\)$|^\\\$$variable = rgba\\([0-9]+,[0-9]+,[0-9]+, [0-9.]+\\)$" "$state/theme/hyprlock.conf" ||
      fail "\\\$$variable is not a colour form hyprlang parses"
  done

  # 9. The 3.x path every other reader in this repo still names follows the
  # switch: it is a link to the directory, so a later switch is seen too.
  ${compatLink}
  [[ -L $HOME/.config/omarchy/current/theme ]] || fail "the legacy theme path is not a link"
  [[ $(readlink "$HOME/.config/omarchy/current/theme") == $(stateOf)/theme ]] ||
    fail "the legacy theme path does not name the state theme"
  grep -qxF 'background = "#000000"' "$HOME/.config/omarchy/current/theme/colors.toml" ||
    fail "the legacy theme path does not resolve to a palette"
  # A switch replaces the directory the link names, and the link follows.
  printf 'accent = "#123456"\n' >"$HOME/.config/omarchy/themes/${theme.themeName}/colors.toml"
  OMARCHY_THEME_HEADLESS=1 omarchy-theme-set ${theme.themeName}
  grep -qxF 'accent = "#123456"' "$HOME/.config/omarchy/current/theme/colors.toml" ||
    fail "the legacy theme path kept reading the theme from before the switch"
  # A real directory of the user's is never replaced by the link.
  mkdir -p "$HOME/.config/omarchy/handmade"
  printf 'mine\n' >"$HOME/.config/omarchy/handmade/colors.toml"
  rm "$HOME/.config/omarchy/current/theme"
  cp -r "$HOME/.config/omarchy/handmade" "$HOME/.config/omarchy/current/theme"
  ${compatLink}
  [[ ! -L $HOME/.config/omarchy/current/theme ]] || fail "a real theme directory was replaced by the link"
  grep -qxF 'mine' "$HOME/.config/omarchy/current/theme/colors.toml" ||
    fail "the user's own theme directory was overwritten"
  rm -rf "$HOME/.config/omarchy/current/theme"

  # 8. De-declaring the old store links leaves the name but no files. That
  # machine still needs the theme, so the condition is the files, not the name.
  rm -rf "$state/theme"
  ${seedCurrent}
  [[ -f $state/theme/colors.toml ]] || fail "a machine that lost its theme files was not reseeded"

  wallpaper="$HOME/.config/omarchy/backgrounds/${theme.themeName}/mine.jpg"
  install -Dm644 "$state/theme/backgrounds/0-glats.png" "$wallpaper"
  ln -nsf "$wallpaper" "$state/background"
  rm -rf "$state/theme"
  ${seedCurrent}
  [[ $(readlink "$state/background") == "$wallpaper" ]] ||
    fail "seeding replaced the user's wallpaper"

  rm -rf "$state/theme" "$state/background"
  mkdir -p "$HOME/.config/omarchy/current"
  ln -nsf "$wallpaper" "$HOME/.config/omarchy/current/background"
  ${seedCurrent}
  [[ $(readlink "$state/background") == "$wallpaper" ]] ||
    fail "seeding lost the wallpaper of the 3.x link"

  touch "$out"
''
