{ pkgs, lib }:

# Runs the persistSettings seed and reset scripts against throwaway homes. Only
# this proves the four filesystem states: absent, a store link from an older
# generation, an existing writable file, and an unrelated link or special file
# that must be left alone. Reset has to restore the currently evaluated seed.
let
  seed = pkgs.writeText "seed.json" ''{"version":1,"seed":"current"}'';
  stale = pkgs.writeText "stale.json" ''{"version":1,"seed":"stale"}'';
  shellConfig = import ../modules/home-manager/lib/quattro-shell-config.nix { inherit pkgs lib; };
  # Both scripts read the target from $HOME at run time.
  seedScript = shellConfig.seedScript {
    inherit seed;
    settingsPath = "$HOME/.config/omarchy/shell.json";
  };
  resetScript = shellConfig.resetScript {
    inherit seed;
    settingsPath = "$HOME/.config/omarchy/shell.json";
  };
in
pkgs.runCommand "quattro-shell-config" { nativeBuildInputs = [ pkgs.bash ]; } ''
  set -euo pipefail

  seed_of() { grep -o '"seed":"[a-z]*"' "$1"; }
  expect() {
    [[ -e $2 ]] || { echo "FAIL: $2 missing" >&2; exit 1; }
    [[ $(seed_of "$2") == '"seed":"'"$1"'"' ]] || {
      echo "FAIL: $2 holds $(seed_of "$2"), want $1" >&2
      exit 1
    }
  }

  # 1. Absent: seeded as a writable regular file.
  export HOME=$(mktemp -d)
  ${seedScript}
  cfg="$HOME/.config/omarchy/shell.json"
  [[ -f $cfg && ! -L $cfg && -w $cfg ]] || { echo "FAIL: absent was not seeded as a writable file" >&2; exit 1; }
  expect current "$cfg"

  # 2. Existing writable file: user edits survive.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy"
  printf '{"version":1,"seed":"mine"}' > "$HOME/.config/omarchy/shell.json"
  ${seedScript}
  expect mine "$HOME/.config/omarchy/shell.json"

  # 3. Store link from an older generation: replaced by the current seed.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy"
  ln -s ${stale} "$HOME/.config/omarchy/shell.json"
  ${seedScript}
  cfg="$HOME/.config/omarchy/shell.json"
  [[ -f $cfg && ! -L $cfg ]] || { echo "FAIL: store link survived seeding" >&2; exit 1; }
  expect current "$cfg"
  expect stale ${stale}

  # 3b. Store link whose generation was collected: also replaced.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy"
  ln -s /nix/store/00000000000000000000000000000000-gone/shell.json "$HOME/.config/omarchy/shell.json"
  ${seedScript}
  cfg="$HOME/.config/omarchy/shell.json"
  [[ -f $cfg && ! -L $cfg ]] || { echo "FAIL: dangling store link survived seeding" >&2; exit 1; }
  expect current "$cfg"

  # 4. Unrelated link: neither replaced nor followed into.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy" "$HOME/dotfiles"
  printf '{"version":1,"seed":"dots"}' > "$HOME/dotfiles/shell.json"
  ln -s "$HOME/dotfiles/shell.json" "$HOME/.config/omarchy/shell.json"
  ${seedScript} 2>/dev/null
  [[ -L $HOME/.config/omarchy/shell.json ]] || { echo "FAIL: dotfile link was replaced" >&2; exit 1; }
  expect dots "$HOME/dotfiles/shell.json"

  # 5. Special file: a directory at that path is left alone.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy/shell.json"
  ${seedScript} 2>/dev/null
  [[ -d $HOME/.config/omarchy/shell.json ]] || { echo "FAIL: directory was replaced" >&2; exit 1; }

  # 6. Reset overwrites a local edit with the evaluated seed.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy"
  printf '{"version":1,"seed":"edited"}' > "$HOME/.config/omarchy/shell.json"
  PATH=${resetScript}/bin:$PATH omarchy-shell-reset >/dev/null
  cfg="$HOME/.config/omarchy/shell.json"
  [[ -f $cfg && ! -L $cfg ]] || { echo "FAIL: reset left something other than a regular file" >&2; exit 1; }
  expect current "$cfg"

  # 7. Reset writes through a dotfile link, as upstream's commit() does.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy" "$HOME/dotfiles"
  printf '{"version":1,"seed":"edited"}' > "$HOME/dotfiles/shell.json"
  ln -s "$HOME/dotfiles/shell.json" "$HOME/.config/omarchy/shell.json"
  PATH=${resetScript}/bin:$PATH omarchy-shell-reset >/dev/null
  [[ -L $HOME/.config/omarchy/shell.json ]] || { echo "FAIL: reset replaced a dotfile link instead of writing through it" >&2; exit 1; }
  expect current "$HOME/dotfiles/shell.json"

  # 8. Reset from a store link replaces the link and leaves the store file.
  export HOME=$(mktemp -d)
  mkdir -p "$HOME/.config/omarchy"
  ln -s ${stale} "$HOME/.config/omarchy/shell.json"
  PATH=${resetScript}/bin:$PATH omarchy-shell-reset >/dev/null
  cfg="$HOME/.config/omarchy/shell.json"
  [[ -f $cfg && ! -L $cfg ]] || { echo "FAIL: reset left a store link" >&2; exit 1; }
  expect current "$cfg"
  expect stale ${stale}

  touch "$out"
''
