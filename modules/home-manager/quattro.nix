inputs:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.omarchy.quattro;
  system = pkgs.stdenv.hostPlatform.system;
  runtime = inputs.self.packages.${system}.omarchy-runtime;
  quickshell = inputs.self.packages.${system}.quickshell;
  runtimePath = "${config.home.homeDirectory}/.local/share/omarchy/quattro";
in
{
  imports = [
    (import ./hyprland-lua.nix inputs)
    (import ./quattro-theme.nix)
    (import ./quattro-shell.nix inputs)
  ];

  config = lib.mkIf cfg.enable {
    # Keep the upstream runtime tree immutable while giving its scripts a
    # stable user-local path. User edits belong under ~/.config/omarchy.
    home.file.".local/share/omarchy/quattro" = {
      source = "${runtime}/share/omarchy";
      recursive = true;
    };

    # The compositor's own PATH decides what an exec-form bind and the
    # autostart's commands reach, and it inherits the session PATH from this
    # profile. bin/omarchy-shell needs socat for its socket before it falls back
    # to qs ipc, default/hypr's autostart runs wl-clip-persist, and
    # omarchy-capture-qr pipes through zbarimg.
    home.packages = [
      quickshell
      pkgs.socat
      pkgs.wl-clip-persist
      pkgs.zbar
    ];
    home.sessionPath = [ "${runtimePath}/bin" ];
    home.sessionVariables.OMARCHY_PATH = runtimePath;
    home.sessionVariables.OMARCHY_SHELL_IPC_TIMEOUT = "2s";

    xdg.configFile."environment.d/90-omarchy-quattro.conf".text = ''
      OMARCHY_PATH=${runtimePath}
      OMARCHY_SHELL_IPC_TIMEOUT=2s
      PATH=${runtimePath}/bin:$PATH
    '';
  };
}
