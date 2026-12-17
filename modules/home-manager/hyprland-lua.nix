inputs:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.omarchy.quattro;
  runtime = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omarchy-runtime;
in
{
  config = lib.mkIf (cfg.enable && config.wayland.windowManager.hyprland.configType == "lua") {
    xdg.configFile = {
      "hypr/hyprland.lua".source = "${runtime}/share/omarchy/config/hypr/hyprland.lua";
    }
    //
      lib.genAttrs
        (map (name: "hypr/${name}.lua") [
          "monitors"
          "input"
          "bindings"
          "looknfeel"
          "autostart"
        ])
        (file: {
          source = lib.mkDefault "${runtime}/share/omarchy/config/${file}";
        });
  };
}
