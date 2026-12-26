{
  pkgs,
  homeManagerLib,
  inputs,
}:
let
  runtime = inputs.self.packages.${pkgs.stdenv.hostPlatform.system}.omarchy-runtime;
  eval =
    extra:
    (homeManagerLib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        (
          { lib, ... }:
          {
            options.omarchy = (import ../config.nix lib).omarchyOptions;
            config = {
              home.username = "lua-test";
              home.homeDirectory = "/home/lua-test";
              home.stateVersion = "26.05";
              omarchy.quattro.enable = true;
              wayland.windowManager.hyprland.configType = "lua";
            };
          }
        )
        (import ../modules/home-manager/hyprland-lua.nix inputs)
        extra
      ];
    }).config.xdg.configFile;
  defaults = eval { };
  userMonitors = pkgs.writeText "monitors.lua" ''
    hl.env("GDK_SCALE", "1")
  '';
  overridden = eval { xdg.configFile."hypr/monitors.lua".source = userMonitors; };
  fromRuntime =
    name:
    toString defaults."hypr/${name}.lua".source == "${runtime}/share/omarchy/config/hypr/${name}.lua";
in
assert builtins.all fromRuntime [
  "hyprland"
  "monitors"
  "input"
  "bindings"
  "looknfeel"
  "autostart"
];
assert toString overridden."hypr/monitors.lua".source == toString userMonitors;
pkgs.runCommand "quattro-lua" { } ''
  a=${runtime}/share/omarchy/default/hypr/autostart.lua
  for command in omarchy-provision-first-run omarchy-launch-shell; do
    if grep -qF "$command" "$a"; then
      echo "Unexpected Lua autostart: $command" >&2
      exit 1
    fi
  done
  grep -qF omarchy-hyprland-monitor-watch "$a"

  # The launcher opens ordinary toplevels, so their class needs these rules to
  # go fullscreen over the bar. Upstream dropped them with its own launcher.
  s=${runtime}/share/omarchy/default/hypr/apps/system.lua
  for rule in 'fullscreen = true' 'float = true' 'animation = "slide"'; do
    grep -qF "o.window(\"org.omarchy.screensaver\", { $rule })" "$s" || {
      echo "Missing screensaver window rule: $rule" >&2
      exit 1
    }
  done
  touch "$out"
''
