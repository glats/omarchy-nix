{
  pkgs,
  lib,
  storeDir ? builtins.storeDir,
}:

# Seed and reset for the theme the module installs under
# ~/.config/omarchy/themes/<name>, and for the current theme it selects once.
# Kept out of the module so the fork check can run both scripts against
# throwaway home directories.
#
# The theme is written as real files, not store links: omarchy-theme-set copies
# it into the state directory, and a copy of a 0444 file is 0444, which the
# switch can no longer remove without reclaiming first. Real files also let the
# user edit a colour without rebuilding, which is how themes work upstream.
rec {
  # Writes each file of `files` under `themesPath/<name>/`, skipping any the
  # user already has. A file that is a store link is Home Manager's own and
  # yields to the current definition; a regular file is the user's and stays.
  # A theme directory that is a link is replaced by one holding real files.
  seedScript =
    {
      files,
      themeName,
      themesPath,
    }:
    pkgs.writeShellScript "omarchy-theme-seed" ''
      set -euo pipefail
      theme="${themesPath}/${themeName}"
      store=${lib.escapeShellArg storeDir}

      # A linked theme directory cannot hold the user's own edits, so replace
      # the link, not what it points at.
      if [[ -L $theme ]]; then
        rm -f "$theme"
      fi
      mkdir -p "$theme"

      ${lib.concatStrings (
        lib.mapAttrsToList (name: file: ''
          target="$theme/${name}"
          write=0
          mkdir -p "$(dirname "$target")"
          if [[ -L $target ]]; then
            case $(readlink "$target" 2>/dev/null || true) in
              "$store"/*) write=1 ;;
              *) echo "omarchy-theme-seed: leaving $target alone, it links outside the Nix store" >&2 ;;
            esac
          elif [[ -e $target && ! -f $target ]]; then
            echo "omarchy-theme-seed: leaving $target alone, it is not a regular file" >&2
          elif [[ ! -e $target ]]; then
            write=1
          fi
          if (( write )); then
            cp ${lib.escapeShellArg "${file}"} "$target.omarchy-seed.$$"
            chmod 0644 "$target.omarchy-seed.$$"
            mv -f "$target.omarchy-seed.$$" "$target"
          fi
        '') files
      )}
    '';

  # Applies the configured theme when the state directory has none to apply.
  # Upstream seeds a fresh machine the same way: OMARCHY_THEME_HEADLESS keeps
  # the switch off the shell, the compositor and the session bus, so this is
  # safe from an activation and cannot repaint a running desktop.
  #
  # The condition is "no theme in place", not "no name": a machine that
  # migrates from the old store links keeps theme.name while losing the files
  # the switch reads, and that machine needs the switch too.
  seedCurrentScript =
    {
      themeName,
    }:
    pkgs.writeShellScript "omarchy-theme-seed-current" ''
      set -euo pipefail
      state="$HOME/.local/state/omarchy/current"
      name=${lib.escapeShellArg themeName}

      if [[ -s $state/theme/colors.toml ]]; then
        exit 0
      fi

      if ! command -v omarchy-theme-set >/dev/null 2>&1; then
        echo "omarchy-theme-seed-current: omarchy-theme-set is not on PATH" >&2
        exit 1
      fi

      # The name is what the switch reads to find the theme; without it the
      # first switch would fall back to a packaged theme instead.
      mkdir -p "$state"
      tmp="$state/theme.name.omarchy-seed.$$"
      printf '%s\n' "$name" >"$tmp"
      mv -f "$tmp" "$state/theme.name"

      legacy="$HOME/.config/omarchy/current/background"
      if [[ ! -e $state/background && -f $legacy ]]; then
        ln -nsf "$(readlink -f "$legacy")" "$state/background"
      fi

      if [[ -f $state/background ]]; then
        export OMARCHY_THEME_SKIP_BACKGROUND=1
      fi

      OMARCHY_THEME_HEADLESS=1 omarchy-theme-set "$name"
    '';

  # hyprlock's theme variables, written into every theme so the lock screen can
  # be configured from whichever theme is in place. Upstream 4.6.3 locks with
  # the shell's own LockView and renders nothing for hyprlock, but a host that
  # keeps `programs.hyprlock` sources ~/.config/omarchy/current/theme/hyprlock.conf.
  # Without this file that source dangles and hyprlock comes up with no password
  # field at all, which on a password lock is a lockout, not a cosmetic loss.
  #
  # The values are the six the v3 generator wrote, in hyprlang's
  # `rgba(int, int, int, float)` form: hyprlang parses the comma form to ARGB
  # itself, so no hex has to be assembled and no alpha arithmetic is guessed.
  # `mix A A 0` is a no-op mix that renders as those three decimal channels.
  lockTemplate = pkgs.writeText "hyprlock.conf.tpl" ''
    # Written by omarchy-theme-set-templates for the theme in place. Consumed by
    # a host whose hyprlock sources this file, and ignored by upstream's lock.
    $color = rgb({{ mix_rgb background background 0 }})
    $inner_color = rgb({{ mix_rgb background background 0 }})
    $outer_color = rgba({{ mix_rgb foreground foreground 0 }}, 0.5)
    $font_color = rgb({{ mix_rgb foreground foreground 0 }})
    $placeholder_color = rgba({{ mix_rgb foreground foreground 0 }}, 0.6)
    $check_color = rgb({{ mix_rgb yellow yellow 0 }})
  '';

  # Points the 3.x theme path at the state directory, so every reader that still
  # names ~/.config/omarchy/current/theme follows the switch. Upstream stopped
  # writing that path in 4.x, but this repo's generated ghostty, kitty,
  # alacritty, mako, zellij, waybar, swayosd and hyprlock configs, and the
  # consumer's hyprlock, all still read it.
  #
  # The link names the directory, not ~/.config/omarchy/themes/<name>: a switch
  # replaces the theme directory in place, and a link to the pre-switch tree
  # would leave every one of those readers on the theme that just went away.
  compatLinkScript = pkgs.writeShellScript "omarchy-theme-link-current" ''
    set -euo pipefail
    compat="$HOME/.config/omarchy/current/theme"
    state="$HOME/.local/state/omarchy/current/theme"

    mkdir -p "$(dirname "$compat")"
    # A populated real directory here is not this module's to replace.
    if [[ -d $compat && ! -L $compat ]] && [[ -n $(ls -A "$compat" 2>/dev/null) ]]; then
      echo "omarchy-theme-link-current: leaving $compat alone, it is a real directory" >&2
      exit 0
    fi
    ln -nsf "$state" "$compat"
  '';

  # Reselects the configured theme using the normal per-theme wallpaper rules.
  resetScript =
    {
      themeName,
    }:
    pkgs.writeShellScriptBin "omarchy-theme-reset" ''
      set -euo pipefail
      if ! command -v omarchy-theme-set >/dev/null 2>&1; then
        echo "omarchy-theme-reset: omarchy-theme-set is not on PATH" >&2
        exit 1
      fi
      omarchy-theme-set ${lib.escapeShellArg themeName}
      echo "Selected the ${themeName} theme"
    '';
}
