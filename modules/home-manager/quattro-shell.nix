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
  quickshell = inputs.self.packages.${system}.quickshell;
  ttfx = inputs.ttfx.packages.${system}.default;
  runtime = inputs.self.packages.${system}.omarchy-runtime;
  runtimePath = "${config.home.homeDirectory}/.local/share/omarchy/quattro";
  legacyBin = "${config.home.homeDirectory}/.local/share/omarchy/bin";
  toml = pkgs.formats.toml { };
  style = toml.generate "quattro-shell-style.toml" cfg.shell.style;
  # Only these panel APIs differ from the retained personal commands.
  panelCommands = pkgs.runCommand "quattro-panel-commands" { } ''
    mkdir -p "$out/bin"
    for command in omarchy-powerprofiles-set omarchy-powerprofiles-list omarchy-battery-status omarchy-theme-bg-set omarchy-theme-bg-next omarchy-system-lock omarchy-hyprland-session-locked omarchy-toggle-idle omarchy-menu-keybindings omarchy-capture-screenshot omarchy-capture-screenrecording omarchy-launch-screensaver; do
      ln -s ${runtime}/share/omarchy/bin/$command "$out/bin/$command"
    done
  '';
  # The seed the shell starts from. Without persistSettings it is deployed as a
  # store link; with it, as a writable copy that the shell may rewrite.
  shellSeed = pkgs.writeText "omarchy-shell.json" (builtins.toJSON cfg.shell.settings);
  shellConfig = import ./lib/quattro-shell-config.nix { inherit pkgs lib; };
  seedSettings = shellConfig.seedScript {
    seed = shellSeed;
    settingsPath = "$HOME/.config/omarchy/shell.json";
  };
  resetSettings = shellConfig.resetScript {
    seed = shellSeed;
    settingsPath = "$HOME/.config/omarchy/shell.json";
  };
  # 4.6.3's own bin must win over the v3 tree: its scripts speak Hyprland
  # 0.57's Lua IPC, and the v3 ones still send `hyprctl keyword`, which 0.57
  # no longer answers. The v3 tree stays behind it for the personal commands
  # upstream never had.
  launchShell = pkgs.writeShellScript "omarchy-quickshell" ''
    export PATH=${
      lib.makeBinPath [
        panelCommands
        pkgs.pulseaudio
        pkgs.libxkbcommon
        pkgs.wtype
        pkgs.vips
        pkgs.v4l-utils
        pkgs.socat
        pkgs.gtk3
        pkgs.wl-clipboard
      ]
    }:${lib.escapeShellArg "${runtime}/share/omarchy/bin"}:${lib.escapeShellArg legacyBin}:$PATH
    exec ${quickshell}/bin/quickshell -n -p ${lib.escapeShellArg "${runtimePath}/shell"}
  '';
in
{
  config = lib.mkIf cfg.shell.enable {
    assertions = [
      {
        assertion = cfg.enable;
        message = "omarchy.quattro.shell.enable requires omarchy.quattro.enable";
      }
      {
        assertion = (cfg.shell.settings.version or null) == 1;
        message = "omarchy.quattro.shell.settings.version must be 1; otherwise upstream ignores the plugin policy";
      }
    ];

    home.packages = [
      ttfx
    ]
    ++ lib.optional cfg.shell.persistSettings resetSettings
    ++ lib.optional (config.wayland.windowManager.hyprland.configType == "hyprlang") (
      lib.hiPrio (
        import ./lib/hyprctl-hyprlang-compat.nix {
          inherit pkgs;
          hyprland = config.wayland.windowManager.hyprland.package;
        }
      )
    );

    # Declared as a store link unless the user opted into persisting shell edits.
    # Rolling persistSettings back to false is safe when a writable file exists:
    # Home Manager moves it aside because consumers set backupFileExtension, so
    # activation does not fail and the layout survives in shell.json.backup.
    xdg.configFile = lib.mkIf (!cfg.shell.persistSettings) {
      "omarchy/shell.json".text = builtins.toJSON cfg.shell.settings;
    };

    home.activation.seedShellSettings = lib.mkIf cfg.shell.persistSettings (
      lib.hm.dag.entryAfter [ "linkGeneration" ] "run ${seedSettings}"
    );
    # With Omarchy owning the theme, the switch writes these three, so Home
    # Manager must not keep them: a store link here would put the palette back
    # on every activation and the shell would follow a theme that no longer
    # runs. Rolling this back is safe because consumers set backupFileExtension,
    # so a real file the switch wrote is moved aside instead of failing.
    home.file = lib.mkIf (!cfg.theme.enable) {
      ".local/state/omarchy/current/theme/shell.toml".source = style;
      ".local/state/omarchy/current/theme/colors.toml".text = ''
        foreground = "#${config.colorScheme.palette.base05}"
        background = "#${config.colorScheme.palette.base00}"
        accent = "#${config.colorScheme.palette.base0D}"
        muted = "#${config.colorScheme.palette.base03}"
        red = "#${config.colorScheme.palette.base08}"
      '';
      ".local/state/omarchy/current/theme/hyprland.lua".text = ''
        hl.config({
          general = {
            col = {
              active_border = "rgba(${config.colorScheme.palette.base0D}aa)",
              inactive_border = "rgba(${config.colorScheme.palette.base01}aa)",
            },
          },
          group = {
            col = {
              border_active = "rgba(${config.colorScheme.palette.base0D}aa)",
              border_inactive = "rgba(${config.colorScheme.palette.base01}aa)",
            },
          },
        })
      '';
    };

    # The shell background reads the state link while hyprlock reads the
    # config link, so adopt the current background once and keep the config
    # link pointing at the state link.
    # Stay Awake moves from the legacy idle-off toggle to the shell's marker.
    home.activation.migrateStayAwake = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      legacy="${config.home.homeDirectory}/.local/state/omarchy/toggles/idle-off"
      marker="${config.home.homeDirectory}/.local/state/omarchy/indicators/stay-awake"
      if [[ -e "$legacy" ]]; then
        run mkdir -p "$(dirname "$marker")"
        run touch "$marker"
        run rm -f "$legacy"
      fi
    '';

    home.activation.seedQuattroBackground = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      state="${config.home.homeDirectory}/.local/state/omarchy/current"
      legacy="${config.xdg.configHome}/omarchy/current"
      run mkdir -p "$state"
      if [[ ! -e "$state/background" && -e "$legacy/background" ]]; then
        run ln -nsf "$(readlink -f "$legacy/background")" "$state/background"
      fi
      if [[ ! -e "$state/theme.name" && -f "$legacy/theme.name" ]]; then
        run cp "$legacy/theme.name" "$state/theme.name"
      fi
      if [[ -e "$state/background" && "$(readlink "$legacy/background")" != "$state/background" ]]; then
        run mkdir -p "$legacy"
        run ln -nsf "$state/background" "$legacy/background"
      fi
    '';

    systemd.user.services.omarchy-shell = {
      Unit = {
        Description = "Omarchy Quattro native shell";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        Type = "simple";
        Environment = [
          "OMARCHY_PATH=${runtimePath}"
          "QS_DISABLE_FILE_WATCHER=1"
          "QS_NO_RELOAD_POPUP=1"
        ];
        ExecStart = "${launchShell}";
        Restart = "on-failure";
        RestartSec = "2s";
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
