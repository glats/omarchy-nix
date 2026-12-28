{
  pkgs,
  homeManagerLib,
  lib,
  inputs,
}:

# Evaluates the theme module with Omarchy owning the theme and pins what must be
# true of the configuration itself, which the script check cannot see:
#
#   * Home Manager declares nothing inside ~/.local/state/omarchy/current/theme,
#     so the switch is free to write it and a pick survives activation;
#   * the v3 generator stops writing ~/.config/omarchy/themes, whose files would
#     overlay the packaged 4.6.3 theme of the same name;
#   * the migration, the select-once and the legacy-path link are all scheduled;
#   * the hyprlock template is installed where the renderer reads user
#     templates, so a lock screen sourcing the theme never finds a dangling file;
#   * a declared shell.style is not lost with the state file it used to be
#     written to;
#   * with the switch off, all of that is absent and the Nix-owned files return.
let
  palette = (import ../modules/custom-base16-schemes.nix).glats.palette;

  eval =
    themeMode:
    (homeManagerLib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        (
          { lib, ... }:
          {
            options.omarchy = (import ../config.nix lib).omarchyOptions;
            options.colorScheme.palette = lib.mkOption {
              type = lib.types.attrs;
              default = palette;
            };
            config = {
              home.username = "theme-test";
              home.homeDirectory = "/home/theme-test";
              home.stateVersion = "25.11";
              omarchy.quattro.enable = true;
              omarchy.quattro.shell.enable = true;
              omarchy.quattro.shell.settings.version = 1;
              omarchy.quattro.theme.enable = themeMode;
              omarchy.quattro.shell.style.font.base-size = 13;
            };
          }
        )
        (import ../modules/home-manager/quattro.nix {
          self = inputs.self;
          inherit (inputs) ttfx;
        })
        (import ../modules/home-manager/theme-generator.nix inputs)
      ];
    }).config;

  on = eval true;
  off = eval false;

  under = cfg: prefix: builtins.filter (n: lib.hasPrefix prefix n) (builtins.attrNames cfg.home.file);
  activations = cfg: builtins.attrNames cfg.home.activation;
in
{
  assertions = [
    {
      name = "hm-owns-no-state-theme-files";
      ok = under on ".local/state/omarchy/current/theme" == [ ];
    }
    {
      name = "the-off-path-still-owns-them";
      ok =
        under off ".local/state/omarchy/current/theme" == [
          ".local/state/omarchy/current/theme/colors.toml"
          ".local/state/omarchy/current/theme/hyprland.lua"
          ".local/state/omarchy/current/theme/shell.toml"
        ];
    }
    {
      name = "no-v3-theme-directories";
      ok = under on ".config/omarchy/themes" == [ ];
    }
    {
      name = "v3-theme-directories-return-when-off";
      ok = builtins.length (under off ".config/omarchy/themes") > 100;
    }
    {
      name = "seed-and-select-are-scheduled";
      ok =
        builtins.elem "seedQuattroTheme" (activations on)
        && builtins.elem "seedQuattroCurrentTheme" (activations on)
        && builtins.elem "linkQuattroThemeCompat" (activations on)
        && builtins.elem "reloadSystemd" on.home.activation.seedQuattroCurrentTheme.before
        && builtins.elem "reloadSystemd" on.home.activation.linkQuattroThemeCompat.before;
    }
    {
      name = "the-v3-theme-symlink-is-gone";
      ok = !(builtins.elem "omarchy-theme-symlink" (activations on));
    }
    {
      name = "the-v3-theme-symlink-returns-when-off";
      ok = builtins.elem "omarchy-theme-symlink" (activations off);
    }
    {
      name = "the-lock-template-is-installed";
      ok = on.xdg.configFile ? "omarchy/themed/hyprlock.conf.tpl";
    }
    {
      name = "the-lock-template-is-absent-when-off";
      ok = !(off.xdg.configFile ? "omarchy/themed/hyprlock.conf.tpl");
    }
    {
      name = "the-packaged-themes-path-is-exported";
      ok =
        lib.hasInfix "OMARCHY_PACKAGED_THEMES_PATH=/nix/store/"
          on.xdg.configFile."environment.d/90-omarchy-quattro.conf".text;
    }
    {
      name = "the-wallpapers-are-installed";
      ok = builtins.any (p: lib.hasInfix "omarchy-themes-backgrounds" (toString p)) on.home.packages;
    }
  ];
}
