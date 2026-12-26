{
  pkgs,
  homeManagerLib,
  inputs,
}:
let
  palette = {
    base00 = "000000";
    base01 = "111111";
    base03 = "333333";
    base05 = "ffffff";
    base08 = "ff0000";
    base0D = "0000ff";
  };
  eval =
    {
      shell,
      quattro ? true,
      version ? 1,
      persistSettings ? false,
    }:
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
              home.username = "shell-test";
              home.homeDirectory = "/home/shell-test";
              home.stateVersion = "26.05";
              omarchy.quattro.enable = quattro;
              omarchy.quattro.shell.enable = shell;
              omarchy.quattro.shell.persistSettings = persistSettings;
              omarchy.quattro.shell.settings = {
                inherit version;
                plugins = [ "omarchy.audio" ];
              };
              omarchy.quattro.shell.style = {
                font.base-size = 12;
              };
            };
          }
        )
        (import ../modules/home-manager/quattro-shell.nix inputs)
      ];
    }).config;
  enabled = eval { shell = true; };
  persisted = eval {
    shell = true;
    persistSettings = true;
  };
  disabled = eval { shell = false; };
in
assert builtins.hasAttr "omarchy-shell" enabled.systemd.user.services;
assert
  (builtins.fromJSON enabled.xdg.configFile."omarchy/shell.json".text).plugins == [ "omarchy.audio" ];
assert
  enabled.systemd.user.services.omarchy-shell.Install.WantedBy == [ "graphical-session.target" ];
assert enabled.systemd.user.services.omarchy-shell.Unit.PartOf == [ "graphical-session.target" ];
assert enabled.systemd.user.services.omarchy-shell.Service.Restart == "on-failure";
assert
  enabled.home.file.".local/state/omarchy/current/theme/colors.toml".text == ''
    foreground = "#ffffff"
    background = "#000000"
    accent = "#0000ff"
    muted = "#333333"
    red = "#ff0000"
  '';
assert
  enabled.home.file.".local/state/omarchy/current/theme/hyprland.lua".text == ''
    hl.config({
      general = {
        col = {
          active_border = "rgba(0000ffaa)",
          inactive_border = "rgba(111111aa)",
        },
      },
      group = {
        col = {
          border_active = "rgba(0000ffaa)",
          border_inactive = "rgba(111111aa)",
        },
      },
    })
  '';
assert
  enabled.home.packages != [ ]
  && !(builtins.any (p: p.name == "omarchy-shell-reset") enabled.home.packages);
# Persisting drops the store link, keeps the same seed elsewhere, and ships the
# reset command; the seeding step is what writes the writable file.
assert !(persisted.xdg.configFile ? "omarchy/shell.json");
assert builtins.hasAttr "seedShellSettings" persisted.home.activation;
assert builtins.any (p: p.name == "omarchy-shell-reset") persisted.home.packages;
assert !(persisted.home.activation ? seedShellSettings) == false;
assert !(builtins.hasAttr "omarchy-shell" disabled.systemd.user.services);
assert !(builtins.hasAttr "omarchy/shell.json" disabled.xdg.configFile);
assert
  !(builtins.tryEval
    (eval {
      shell = true;
      version = 0;
    }).home.activationPackage.drvPath
  ).success;
pkgs.runCommand "quattro-shell" { } ''
  touch "$out"
''
