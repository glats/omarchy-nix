{
  pkgs,
  lib,
  storeDir ? builtins.storeDir,
}:

# Seed and reset for ~/.config/omarchy/shell.json when
# omarchy.quattro.shell.persistSettings is on. Kept out of the module so the
# fork test can run both scripts against throwaway home directories.
#
# settingsPath is a shell word, not a literal: pass "$HOME/.config/omarchy/
# shell.json" so the scripts follow the home directory they run under.
rec {
  # A store link is Home Manager's own and must yield to the current seed, or an
  # upgrade would keep serving the previous generation's settings. Anything else
  # at that path belongs to the user: a regular file is never overwritten and an
  # unrelated symlink or special file is only reported.
  seedScript =
    {
      seed,
      settingsPath,
    }:
    pkgs.writeShellScript "omarchy-shell-seed" ''
      set -euo pipefail
      target="${settingsPath}"
      seed=${lib.escapeShellArg "${seed}"}
      replace=0
      if [[ -L $target ]]; then
        # A generation that garbage collection removed still reads as a store
        # link through the raw target, while readlink -f finds nothing.
        resolved=$(readlink "$target" 2>/dev/null || true)
        case $resolved in
          ${storeDir}/*) replace=1 ;;
          *) echo "omarchy-shell-seed: leaving $target alone, it links outside the Nix store" >&2 ;;
        esac
      elif [[ -e $target && ! -f $target ]]; then
        echo "omarchy-shell-seed: leaving $target alone, it is not a regular file" >&2
      elif [[ ! -e $target ]]; then
        replace=1
      fi
      if (( replace )); then
        mkdir -p "$(dirname "$target")"
        tmp="$target.omarchy-seed.$$"
        cp "$seed" "$tmp"
        chmod 0644 "$tmp"
        mv -f "$tmp" "$target"
      fi
    '';

  # Upstream's `omarchy refresh shell` also runs `omarchy-bar defaults` and
  # restarts the shell. Neither belongs here: the seed is the Nix defaults the
  # user already reviewed, and a restart would drop the running session's state.
  # FileView watches shell.json, so an atomic replace plus reloadConfig is
  # enough; both calls are best effort because the shell may not be running.
  resetScript =
    {
      seed,
      settingsPath,
    }:
    pkgs.writeShellScriptBin "omarchy-shell-reset" ''
      set -euo pipefail
      target="${settingsPath}"
      seed=${lib.escapeShellArg "${seed}"}
      # Write through a writable dotfile link the way upstream's commit() does,
      # so a shell.json kept in dotfiles stays a link.
      if [[ -L $target ]]; then
        resolved=$(readlink "$target" 2>/dev/null || true)
        case $resolved in
          ${storeDir}/* | "") ;;
          *) if [[ -w $(dirname "$resolved") ]]; then target=$resolved; fi ;;
        esac
      fi
      mkdir -p "$(dirname "$target")"
      tmp=$(mktemp "$target.omarchy-shell-reset.XXXXXX")
      cp "$seed" "$tmp"
      chmod 0644 "$tmp"
      mv -f "$tmp" "$target"
      echo "Restored the Nix shell settings in $target"
      if command -v omarchy-shell >/dev/null 2>&1; then
        omarchy-shell shell reloadConfig >/dev/null 2>&1 ||
          omarchy-shell -q shell rescanPlugins >/dev/null 2>&1 || true
      fi
    '';
}
