{
  description = "Omarchy - Base configuration flake";
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    # Use v0.53.0+ for start-hyprland script support
    hyprland.url = "github:hyprwm/Hyprland/v0.54.3";
    nix-colors.url = "github:misterio77/nix-colors";
    elephant.url = "github:abenz1267/elephant";
    walker.url = "github:abenz1267/walker/v2.15.2";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Quattro uses one newer Linux dependency boundary. Keep these inputs
    # separate from the v3 inputs above so adding the portable source package
    # does not replace the current desktop runtime.
    quattro-nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    quattro-home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "quattro-nixpkgs";
    };

    # The source is intentionally pinned to an upstream commit rather than a
    # moving branch. Arch-only install and migration machinery stays outside
    # this package; later modules consume only the portable runtime data.
    omarchy-quattro = {
      url = "github:omacom/omarchy/470ba00c2fc246eaa5903863d9a81c48225687e1";
      flake = false;
    };
    # Quattro's screensaver renders with ttfx, which nixpkgs does not ship.
    ttfx = {
      url = "github:omacom/ttfx/921bd551c308c235e01c5867f0199efe0691c271";
      inputs.nixpkgs.follows = "quattro-nixpkgs";
    };
  };
  outputs =
    inputs@{
      self,
      nixpkgs,
      hyprland,
      nix-colors,
      elephant,
      walker,
      home-manager,
      quattro-nixpkgs,
      quattro-home-manager,
      omarchy-quattro,
      ttfx,
    }:
    let
      quattroSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      quattroPkgs = system: import quattro-nixpkgs { inherit system; };
    in
    {
      packages = builtins.listToAttrs (
        map (system: {
          name = system;
          value = {
            quattro-hyprland = (quattroPkgs system).hyprland;
            quattro-portals = (quattroPkgs system).xdg-desktop-portal-hyprland;
            omarchy-runtime = (quattroPkgs system).callPackage ./packages/omarchy-runtime {
              source = omarchy-quattro;
              omasnap = (quattroPkgs system).callPackage ./packages/omasnap.nix { };
              omarchy-screensaver = (quattroPkgs system).callPackage ./packages/omarchy-screensaver.nix { };
              runtimeDependencies = with (quattroPkgs system); [
                coreutils
                findutils
                gawk
                gnugrep
                gnused
                jq
                systemd
                util-linux

                # bin/omarchy-shell talks to the running shell over its own
                # socket with socat before falling back to qs ipc, and treats
                # a missing socat as "not responding" because it only
                # recognises socat's own connect error. default/hypr's
                # autostart also runs wl-clip-persist, and omarchy-capture-qr
                # pipes through zbarimg.
                socat
                wl-clip-persist
                zbar
              ];
            };
            omarchy-speedtest = (quattroPkgs system).callPackage ./packages/omarchy-speedtest.nix { };
            # Omarchy's apps. nixpkgs ships its own unrelated `folio`, a notes
            # app, so this one is namespaced; the binary and the desktop entry
            # still say folio.
            omarchy-folio = (quattroPkgs system).callPackage ./packages/folio.nix { };
            omaview = (quattroPkgs system).callPackage ./packages/omaview.nix { };
            omawrite = (quattroPkgs system).callPackage ./packages/omawrite.nix { };
            omacalc = (quattroPkgs system).callPackage ./packages/omacalc.nix { };
            plain = (quattroPkgs system).callPackage ./packages/plain.nix { };
            omacut = (quattroPkgs system).callPackage ./packages/omacut.nix { };
            signed = (quattroPkgs system).callPackage ./packages/signed.nix { };
            hype = (quattroPkgs system).callPackage ./packages/hype.nix { };
            monologue = (quattroPkgs system).callPackage ./packages/monologue.nix { };
            omarchy-screensaver = (quattroPkgs system).callPackage ./packages/omarchy-screensaver.nix { };
            omasnap = (quattroPkgs system).callPackage ./packages/omasnap.nix { };
            omarchy-themes-backgrounds =
              (quattroPkgs system).callPackage ./packages/omarchy-themes-backgrounds.nix { };
            quickshell = (quattroPkgs system).quickshell;
          };
        }) quattroSystems
      );

      checks = builtins.listToAttrs (
        map (system: {
          name = system;
          value.quattro-toolchain = import ./tests/quattro-toolchain.nix {
            pkgs = quattroPkgs system;
          };
          value.quattro-shell = import ./tests/quattro-shell.nix {
            pkgs = quattroPkgs system;
            homeManagerLib = quattro-home-manager.lib;
            inherit inputs;
          };
          value.quattro-shell-config = import ./tests/quattro-shell-config.nix {
            pkgs = quattroPkgs system;
            lib = (quattroPkgs system).lib;
          };
          value.quattro-lua = import ./tests/quattro-lua.nix {
            pkgs = quattroPkgs system;
            homeManagerLib = quattro-home-manager.lib;
            inherit inputs;
          };
          value.quattro-palette = import ./tests/quattro-palette.nix {
            pkgs = quattroPkgs system;
            inherit inputs;
          };
          value.quattro-theme-switch = import ./tests/quattro-theme-switch.nix {
            pkgs = quattroPkgs system;
            lib = (quattroPkgs system).lib;
            inherit inputs;
          };
          value.quattro-theme-mode = import ./tests/quattro-theme-mode.nix {
            pkgs = quattroPkgs system;
            lib = (quattroPkgs system).lib;
            inherit inputs;
          };
          value.quattro-theme-mode-eval =
            let
              pkgs = quattroPkgs system;
              lib = pkgs.lib;
              cfg = import ./tests/quattro-theme-mode-eval.nix {
                inherit pkgs lib;
                homeManagerLib = quattro-home-manager.lib;
                inherit inputs;
              };
              failed = builtins.filter (a: !a.ok) cfg.assertions;
            in
            if failed == [ ] then
              pkgs.runCommand "quattro-theme-mode-eval" { } "touch $out"
            else
              throw "quattro-theme-mode-eval: ${lib.concatMapStringsSep ", " (a: a.name) failed}";
        }) quattroSystems
      );

      nixosModules = {
        default =
          {
            config,
            lib,
            pkgs,
            ...
          }:
          {
            imports = [
              (import ./modules/nixos/default.nix inputs)
            ];

            options.omarchy = (import ./config.nix lib).omarchyOptions;
            config = {
              nixpkgs.config.allowUnfree = true;
            };
          };
      };

      homeManagerModules = {
        default =
          {
            config,
            lib,
            pkgs,
            osConfig ? { },
            ...
          }:
          {
            imports = [
              nix-colors.homeManagerModules.default
              (import ./modules/home-manager/default.nix inputs)
            ];
            options.omarchy = (import ./config.nix lib).omarchyOptions;
            config = lib.mkIf (osConfig ? omarchy) {
              omarchy = osConfig.omarchy or { };
            };
          };

        # Standalone btop module — glats theme + settings without the full
        # omarchy desktop (Hyprland, waybar, walker, etc.).
        #
        # Consumers must import nix-colors themselves before this module
        # (btop.nix reads config.colorScheme.palette at eval time).
        btop =
          {
            config,
            lib,
            pkgs,
            ...
          }:
          {
            imports = [
              (import ./modules/home-manager/btop.nix)
            ];
          };

        # Standalone fcitx5 module — IME packages + env + config + autostart
        # without the full omarchy desktop (Hyprland, waybar, walker, etc.).
        #
        # The module reads `config.omarchy.fcitx5.enable`, so we declare
        # the omarchy options here (mirroring what homeManagerModules.default
        # does). Consumers set `omarchy.fcitx5.enable = true` to opt in.
        fcitx5 =
          {
            config,
            lib,
            pkgs,
            ...
          }:
          {
            imports = [
              (import ./modules/home-manager/fcitx5.nix)
            ];
            options.omarchy = (import ./config.nix lib).omarchyOptions;
          };
      };

      formatter.x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt;
      formatter.aarch64-linux = nixpkgs.legacyPackages.aarch64-linux.nixfmt;
    };
}
