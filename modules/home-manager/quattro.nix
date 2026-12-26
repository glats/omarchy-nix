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
  speedtest = inputs.self.packages.${system}.omarchy-speedtest;
  quickshell = inputs.self.packages.${system}.quickshell;
  # Upstream's own apps. The keybindings and the file associations name them by
  # the commands they install (omaview, omawrite, omacalc), so they have
  # to be on the session PATH; nothing here writes the MIME defaults.
  apps = map (name: inputs.self.packages.${system}.${name}) [
    "omaview"
    "omawrite"
    "omacalc"
    "plain"
    "omacut"
    "signed"
    "hype"
    "monologue"
  ];
  runtimePath = "${config.home.homeDirectory}/.local/share/omarchy/quattro";
in
{
  imports = [
    (import ./hyprland-lua.nix inputs)
    (import ./quattro-theme.nix)
    (import ./quattro-theme-mode.nix inputs)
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
      inputs.self.packages.${system}.omarchy-folio
      quickshell
      pkgs.socat
      pkgs.wl-clip-persist
      pkgs.zbar
      speedtest
    ]
    ++ lib.optionals cfg.apps.enable apps;
    home.sessionPath = [ "${runtimePath}/bin" ];
    home.sessionVariables.OMARCHY_PATH = runtimePath;
    home.sessionVariables.OMARCHY_SHELL_IPC_TIMEOUT = "2s";
    # Upstream's network speed test panel expects the client at Arch's
    # /usr/lib/omarchy/speedtest; point the launcher at the packaged binary.
    home.sessionVariables.OMARCHY_SPEEDTEST_BINARY = "${speedtest}/bin/omarchy-speedtest";

    xdg.configFile."environment.d/90-omarchy-quattro.conf".text = ''
      OMARCHY_PATH=${runtimePath}
      OMARCHY_SHELL_IPC_TIMEOUT=2s
      OMARCHY_SPEEDTEST_BINARY=${speedtest}/bin/omarchy-speedtest
      PATH=${runtimePath}/bin:$PATH
    '';
  };
}
