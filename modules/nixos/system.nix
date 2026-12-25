inputs:
{
  config,
  pkgs,
  lib,
  ...
}:
let
  cfg = config.omarchy;
  packages = import ../packages.nix { inherit pkgs config lib; };
  # The greeter runs the same compositor the session uses, so a pinned
  # package cannot drift into an unpinned nixpkgs Hyprland.
  hyprlandPkg = config.programs.hyprland.package;

  # Hyprland 0.55 added Lua configuration and 0.57 dropped the Hyprlang
  # parser, so the greeter config format follows the greeter compositor.
  greeterLuaCapable = lib.versionAtLeast (lib.versions.majorMinor hyprlandPkg.version) "0.55";
  greeterConfigPath =
    if greeterLuaCapable then "/etc/greetd/hyprland.lua" else "/etc/greetd/hyprland.conf";

  # wayvnc config file for the greeter session. Built lazily — only
  # realized when omarchy.greeter.wayvnc.enable = true pulls it into
  # the tmpfiles rule below. Content is key=value per line, the format
  # wayvnc expects.
  wayvncConfigFile = pkgs.writeText "wayvnc-greeter-config" (
    lib.concatStringsSep "\n" [
      "address=${cfg.greeter.wayvnc.address}"
      "port=${toString cfg.greeter.wayvnc.port}"
      "enable_pam=${if cfg.greeter.wayvnc.enable_pam then "true" else "false"}"
    ]
  );

  # ── Greeter layout indicator (hyprctl notify-based) ─────────────────
  # Uses hyprctl notify (compositor-internal) to show "ES"/"LATAM" at the
  # login screen. XKB grp:alt_shift_toggle handles the actual layout switch
  # via input.kb_options. A background polling script (greetd-kb-monitor)
  # watches hyprctl devices every 1s and shows a notification when the
  # active layout changes. An initial notification (greetd-kb-notify) shows
  # the current layout before the greeter launches.
  # Gated on cfg.greeter.layoutIndicator.enable.
  greetdKbNotify = pkgs.writeShellScriptBin "greetd-kb-notify" ''
    ACTIVE=$(${hyprlandPkg}/bin/hyprctl devices -j 2>/dev/null \
      | ${pkgs.jq}/bin/jq -r '[.keyboards[] | select(.name | test("video-bus|power-button|sleep-button|thinkpad-extra|hl-virtual-keyboard") | not)] | .[0].active_keymap // empty' 2>/dev/null)
    case "$ACTIVE" in
      *Latino*|*Latin*) LABEL="LATAM" ;;
      *Spanish*) LABEL="ES" ;;
      *) LABEL="?" ;;
    esac
    ${hyprlandPkg}/bin/hyprctl notify -1 4000 "rgb(cdd6f4)" "fontsize:20  $LABEL"
  '';

  # Monitors keyboard layout changes every 1s and shows notification
  # when the active layout switches. Uses polling instead of keybind
  # because XKB grp:alt_shift_toggle consumes the key event before
  # Hyprland can process it. Backgrounded in the greeter Hyprland
  # session via exec-once with &.
  greetdKbMonitor = pkgs.writeShellScriptBin "greetd-kb-monitor" ''
    PREV=""
    FIRST=1
    while true; do
      ACTIVE=$(${hyprlandPkg}/bin/hyprctl devices -j 2>/dev/null \
        | ${pkgs.jq}/bin/jq -r '[.keyboards[] | select(.name | test("video-bus|power-button|sleep-button|thinkpad-extra|hl-virtual-keyboard") | not)] | .[0].active_keymap // empty' 2>/dev/null)
      if [ "$FIRST" = "1" ]; then
        PREV="$ACTIVE"
        FIRST=0
      elif [ -n "$ACTIVE" ] && [ "$ACTIVE" != "$PREV" ]; then
        PREV="$ACTIVE"
        case "$ACTIVE" in
          *Latino*|*Latin*) LABEL="LATAM" ;;
          *Spanish*) LABEL="ES" ;;
          *) LABEL="?" ;;
        esac
        ${hyprlandPkg}/bin/hyprctl notify -1 4000 "rgb(cdd6f4)" "fontsize:20  $LABEL"
      fi
      sleep 1
    done
  '';

  elephantPkg = inputs.elephant.packages.${pkgs.stdenv.hostPlatform.system}.elephant;

  providersPkg = inputs.elephant.packages.${pkgs.stdenv.hostPlatform.system}.elephant-providers;

  elephantCombined = pkgs.stdenv.mkDerivation {
    pname = "elephant-with-providers";
    version = "2.17.2-patched";
    dontUnpack = true;

    buildInputs = [
      elephantPkg
      providersPkg
    ];

    nativeBuildInputs = with pkgs; [ makeWrapper ];

    installPhase = ''
      mkdir -p $out/bin $out/lib/elephant
      cp ${elephantPkg}/bin/elephant $out/bin/
      cp -r ${providersPkg}/lib/elephant/providers $out/lib/elephant/
    '';

    postFixup = ''
      wrapProgram $out/bin/elephant \
        --prefix PATH : ${
          pkgs.lib.makeBinPath (
            with pkgs;
            [
              bash # Required for executing desktop entries (sh command)
              wl-clipboard
              libqalculate
              imagemagick
              bluez
            ]
          )
        } \
        --suffix PATH : /run/current-system/sw/bin:/etc/profiles/per-user/${cfg.username}/bin:/run/wrappers/bin
    '';
  };
in
{
  # Create /bin/bash symlink for Omarchy script compatibility.
  # When greeter wayvnc is enabled, also deploy the wayvnc config
  # file (and its parent directories) into the greeter user's home so
  # the greeter Hyprland session can launch wayvnc with the configured
  # address/port/PAM settings. The `+` prefix on the `f` rule tells
  # systemd-tmpfiles to copy the contents of the source derivation
  # into the target file, preserving newlines in the wayvnc config.
  systemd.tmpfiles.rules = [
    "L+ /bin/bash - - - - ${pkgs.bash}/bin/bash"
  ]
  ++ lib.optionals cfg.greeter.wayvnc.enable [
    "d /var/lib/greeter/.config 0750 greeter greeter - -"
    "d /var/lib/greeter/.config/wayvnc 0750 greeter greeter - -"
    "C+ /var/lib/greeter/.config/wayvnc/config 0640 greeter greeter - ${wayvncConfigFile}"
  ];

  security.rtkit.enable = true;

  # PAM configuration for hyprlock (required for authentication)
  security.pam.services.hyprlock = { };

  services.pulseaudio.enable = false;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
    jack.enable = true;
  };

  # Seamless boot and login experience
  boot = lib.mkIf cfg.seamless_boot.enable {
    # Plymouth boot splash
    plymouth = {
      enable = true;
      theme = cfg.seamless_boot.plymouth_theme;
      themePackages = packages.plymouthThemes;
    };

    # Silent boot configuration
    consoleLogLevel = lib.mkIf cfg.seamless_boot.silent_boot 3;
    initrd.verbose = lib.mkIf cfg.seamless_boot.silent_boot false;
    kernelParams = lib.mkIf cfg.seamless_boot.silent_boot [
      "quiet"
      "splash"
      "loglevel=3"
      "systemd.show_status=auto"
      "udev.log_priority=3"
      "rd.udev.log_level=3"
      "boot.shell_on_fail"
    ];
  };

  # UWSM integration for Hyprland
  # Decoupled from `omarchy.seamless_boot.enable` so that omarchy userland
  # scripts (omarchy-launch-walker, omarchy-toggle-*, omarchy-restart-app,
  # etc.) can always invoke `uwsm-app` to start GUI daemons as detached
  # children of the session, even when the host uses a traditional login
  # manager (tuigreet) and does not enable Plymouth/auto-login.
  programs.uwsm.enable = true;

  # Login configuration.
  #
  # Escape hatch: if the Hyprland/ReGreet greeter ever fails to start and
  # the user is locked out, append `systemd.mask=greetd.service` to the
  # kernel command line at the bootloader to skip greetd entirely and
  # fall back to a VT login prompt. The console keymap (omarchy.tty) is
  # preserved untouched, so the VT login still has a working keyboard.
  services.greetd =
    let
      # Use seamless_boot.username if set, otherwise fall back to main username
      loginUser = if cfg.seamless_boot.username != null then cfg.seamless_boot.username else cfg.username;
    in
    {
      enable = true;
      settings = lib.mkMerge [
        # Seamless auto-login when enabled
        (lib.mkIf cfg.seamless_boot.enable {
          initial_session = {
            command = "${pkgs.uwsm}/bin/uwsm start hyprland-uwsm.desktop";
            user = loginUser;
          };
          default_session = {
            command = "${pkgs.uwsm}/bin/uwsm start hyprland-uwsm.desktop";
            user = loginUser;
          };
        })
        # TUI greeter (default when seamless_boot is disabled)
        (lib.mkIf (!cfg.seamless_boot.enable && cfg.greeter.type == "tuigreet") {
          default_session.command = "${pkgs.tuigreet}/bin/tuigreet --time --cmd '${pkgs.uwsm}/bin/uwsm start hyprland-uwsm.desktop'";
        })
        # ReGreet (GTK) inside a minimal Hyprland session — exposes the
        # keyboard layout toggle at the login screen. `lib.mkForce` overrides
        # the `cage` default_session that `services.displayManager.regreet.enable` would
        # otherwise install via its own `lib.mkDefault`.
        (lib.mkIf (!cfg.seamless_boot.enable && cfg.greeter.type == "regreet") {
          default_session = {
            command = lib.mkForce "${pkgs.systemd}/bin/systemd-cat -t hyprland-greeter -- ${hyprlandPkg}/bin/start-hyprland -- --config ${greeterConfigPath}";
            user = "greeter";
          };
        })
      ];
    };

  # ReGreet: enable the module (package, GTK theme hooks, config helpers).
  # Its built-in cage default_session is overridden above via `lib.mkForce`.
  services.displayManager.regreet.enable = lib.mkIf (cfg.greeter.type == "regreet") true;

  # Dark theme matching Nautilus (libadwaita) look.
  services.displayManager.regreet.settings = lib.mkIf (cfg.greeter.type == "regreet") {
    GTK = {
      application_prefer_dark_theme = true;
    };
  };

  # ReGreet refuses to run as root; create a dedicated non-root user.
  # `video` membership is required for Hyprland KMS access in the greeter
  # session.
  users.users.greeter = lib.mkIf (cfg.greeter.type == "regreet") {
    isSystemUser = true;
    group = "greeter";
    extraGroups = [ "video" ];
    home = "/var/lib/greeter";
    createHome = true;
  };
  users.groups.greeter = lib.mkIf (cfg.greeter.type == "regreet") { };

  # Greeter Hyprland config. Hyprland 0.55 added Lua configuration and
  # 0.57 dropped the Hyprlang parser, so the config format follows the
  # greeter compositor: 0.55+ reads `hyprland.lua`, older releases read
  # `hyprland.conf`. Both files carry the same behavior: monitor rules,
  # cursor environment, optional greeter wayvnc and layout monitor, then
  # ReGreet, exiting the compositor once ReGreet returns. Keyboard layout
  # and XKB options come from `omarchy.greeter.keyboard.*` so the user's
  # Alt+Shift toggle works at the password prompt.
  environment.etc = lib.mkIf (cfg.greeter.type == "regreet") (
    let
      greeterScript = pkgs.writeShellScriptBin "greetd-regreet-start" ''
        # ── Phase 1: monitor selection ──────────────────────────────
        # Logs to stderr (captured into the journal by systemd-cat). 2s
        # budget (20 × 100ms) for Hyprland monitor enumeration — up from
        # the old 1s (10 × 100ms) which occasionally raced on cold boot.
        # Hyprctl failures must not disappear: a rejected command prints the
        # reason on stdout and exits non-zero, so both are echoed to stderr
        # (the journal through systemd-cat).
        runHpr() {
          label="$1"
          shift
          if ! out=$("$@" 2>&1); then
            echo "[greetd-regreet-start] ERROR: $label failed ($out)" >&2
          elif [ -n "$out" ] && [ "$out" != "ok" ]; then
            echo "[greetd-regreet-start] $label: $out" >&2
          fi
        }

        FOCUS='${cfg.greeter.focusMonitor}'

        if [ -n "$FOCUS" ]; then
          enumerated=0
          for _ in $(seq 1 20); do
            if ${hyprlandPkg}/bin/hyprctl monitors -j 2>/dev/null \
              | ${pkgs.jq}/bin/jq -e 'length > 0' >/dev/null 2>&1; then
              enumerated=1
              break
            fi
            sleep 0.1
          done
          if [ "$enumerated" -eq 0 ]; then
            echo "[greetd-regreet-start] WARNING: monitor enumeration timed out after 2s" >&2
          fi

          # Match the target monitor by description substring.
          TARGET_MON=$(${hyprlandPkg}/bin/hyprctl monitors all -j 2>/dev/null \
            | ${pkgs.jq}/bin/jq -r --arg d "$FOCUS" \
              '.[] | select((.description // "") | contains($d)) | .name' \
            | head -1)

          if [ -n "$TARGET_MON" ] && [ "$TARGET_MON" != "null" ]; then
            echo "[greetd-regreet-start] focusing monitor: $TARGET_MON" >&2
            # Disable every external monitor except the target.
            for m in $(${hyprlandPkg}/bin/hyprctl monitors all -j 2>/dev/null \
              | ${pkgs.jq}/bin/jq -r '.[].name'); do
              case "$m" in
                eDP-*) ;;
                "$TARGET_MON") ;;
                *) ${disableMonitor "$m"} ;;
              esac
            done
            ${focusMonitor "$TARGET_MON"}
          else
            echo "[greetd-regreet-start] WARNING: no monitor matched focus '$FOCUS'" >&2
          fi
        fi

        # ── Phase 2: internal panel disable ─────────────────────────
        echo "[greetd-regreet-start] checking external displays" >&2
        for s in /sys/class/drm/card*-*/status; do
          case "$s" in *-eDP-*) continue;; esac
          read -r st < "$s" 2>/dev/null
          if [ "$st" = connected ]; then
            echo "[greetd-regreet-start] external display connected; disabling eDP-1" >&2
            ${disableMonitor "eDP-1"}
            break
          fi
        done
        echo "[greetd-regreet-start] panel disable done" >&2

        ${lib.optionalString cfg.greeter.layoutIndicator.enable ''
          # ── Phase 2b: show initial keyboard layout notification ───────
          ${greetdKbNotify}/bin/greetd-kb-notify
        ''}

        # ── Phase 3: launch greeter ─────────────────────────────────
        echo "[greetd-regreet-start] launching regreet" >&2
        ${pkgs.regreet}/bin/regreet
        ${exitCompositor}
      '';
      # `keyword monitor` exists only for the Hyprlang config manager; the
      # Lua manager applies the same rule through `eval`. Every call keeps
      # hyprctl's answer: a rejected command prints its error on stdout and
      # exits non-zero, so it is reported on the journal instead of being
      # discarded.

      disableMonitor =
        output:
        if greeterLuaCapable then
          ''runHpr "disable ${output}" ${hyprlandPkg}/bin/hyprctl eval "hl.monitor({ output = '${output}', disabled = true })"''
        else
          ''runHpr "disable ${output}" ${hyprlandPkg}/bin/hyprctl keyword monitor "${output},disable"'';
      focusMonitor =
        output:
        if greeterLuaCapable then
          ''runHpr "focus ${output}" ${hyprlandPkg}/bin/hyprctl dispatch "hl.dsp.focus({ monitor = '${output}' })"''
        else
          ''runHpr "focus ${output}" ${hyprlandPkg}/bin/hyprctl dispatch focusmonitor "${output}"'';
      exitCompositor =
        if greeterLuaCapable then
          ''runHpr "exit" ${hyprlandPkg}/bin/hyprctl dispatch "hl.dsp.exit()"''
        else
          ''runHpr "exit" ${hyprlandPkg}/bin/hyprctl dispatch exit'';

      # `omarchy.greeter.monitors` entries keep the Hyprlang monitor spec
      # (`desc:...,MODE,POSITION,SCALE[,FIELD,VALUE]...`). `hl.monitor`
      # takes the same fields as a table, so the spec is split on the
      # commas separating its fields. Numeric fields are emitted bare;
      # everything else is a quoted string.
      numericMonitorFields = [
        "transform"
        "bitdepth"
        "vrr"
        "supports_wide_color"
        "supports_hdr"
        "sdr_max_luminance"
        "max_avg_luminance"
        "max_luminance"
      ];
      luaMonitorCall =
        spec:
        let
          parts = lib.splitString "," spec;
          at = index: builtins.elemAt parts index;
          fieldLines = lib.imap0 (
            index: _:
            let
              name = at (4 + index * 2);
              value = at (5 + index * 2);
            in
            if builtins.elem name numericMonitorFields then
              "  ${name} = ${value},"
            else
              "  ${name} = ${builtins.toJSON value},"
          ) (lib.range 0 (builtins.div (builtins.length parts - 4) 2 - 1));
          isDisabled =
            builtins.length parts >= 2
            && builtins.elem (at 1) [
              "disable"
              "disabled"
            ];
          layoutFields = [
            "  mode = ${builtins.toJSON (at 1)},"
            "  position = ${builtins.toJSON (at 2)},"
            "  scale = ${builtins.toJSON (at 3)},"
          ];
        in
        lib.concatStringsSep "\n" (
          [
            "hl.monitor({"
            "  output = ${builtins.toJSON (at 0)},"
          ]
          ++ (if isDisabled then [ "  disabled = true," ] else layoutFields ++ fieldLines)
          ++ [ "})" ]
        )
        + "\n";
      cursorEnv = lib.optionalAttrs (cfg.greeter.cursor.theme != "") {
        XCURSOR_THEME = cfg.greeter.cursor.theme;
        HYPRCURSOR_THEME = cfg.greeter.cursor.theme;
        XCURSOR_SIZE = toString cfg.greeter.cursor.size;
        HYPRCURSOR_SIZE = toString cfg.greeter.cursor.size;
      };
      # wayvnc comes before greetd-regreet-start so the backgrounded VNC
      # server is already listening when ReGreet maps. In Lua, `hl.on` at
      # "hyprland.start" is the counterpart of `exec-once`: it fires once
      # per compositor process, so a reload cannot spawn a second greeter
      # or VNC server.
      wayvncOutputFlag = lib.optionalString (cfg.greeter.wayvnc.output != "") (
        "-o " + cfg.greeter.wayvnc.output + " "
      );
      startCommands =
        lib.optionals cfg.greeter.wayvnc.enable [
          "${pkgs.wayvnc}/bin/wayvnc ${wayvncOutputFlag}${cfg.greeter.wayvnc.address} ${toString cfg.greeter.wayvnc.port} &"
        ]
        ++ lib.optionals cfg.greeter.layoutIndicator.enable [
          "${greetdKbMonitor}/bin/greetd-kb-monitor &"
        ]
        # Hyprland's exec path redirects a command's stdout/stderr to
        # /dev/null, so the greeter script's diagnostics are routed to the
        # journal explicitly. ReGreet inherits that stdio.
        ++ [
          "${pkgs.systemd}/bin/systemd-cat -t greetd-regreet-start -- ${greeterScript}/bin/greetd-regreet-start"
        ];
      luaStartBlocks = lib.concatMapStrings (cmd: ''
        hl.on("hyprland.start", function()
          hl.exec_cmd(${builtins.toJSON cmd})
        end)
      '') startCommands;
      luaInputBlock = lib.optionalString (cfg.greeter.keyboard.layouts != [ ]) ''
        hl.config({
          input = {
            kb_layout = ${builtins.toJSON (lib.concatStringsSep "," cfg.greeter.keyboard.layouts)},
            kb_options = ${builtins.toJSON cfg.greeter.keyboard.options},
          },
        })
      '';
      luaMiscBlock = ''
        hl.config({
          misc = {
            disable_hyprland_logo = true,
            disable_splash_rendering = true,
            disable_hyprland_guiutils_check = true,
          },
        })
      '';
      # Hyprland opens its own update screen from a version keeper and its
      # donation screen from a nag manager on a fresh major version, both as
      # an on-top window the login screen does not own. Upstream Omarchy stops
      # them in default/hypr/envs.lua, which this greeter config never loads
      # (default/splash/greeter.lua sets them for its own splash greeter).
      luaEcosystemBlock = ''
        hl.config({
          ecosystem = {
            no_update_news = true,
            no_donation_nag = true,
          },
        })
      '';
      luaConfig = lib.concatStringsSep "\n" (
        map luaMonitorCall cfg.greeter.monitors
        ++ lib.mapAttrsToList (name: value: ''hl.env("${name}", "${value}")'') cursorEnv
        ++ [
          luaStartBlocks
          luaInputBlock
          luaMiscBlock
          luaEcosystemBlock
        ]
      );
      hyprlangConfig = ''
        ${lib.concatMapStrings (spec: "monitor = ${spec}\n") cfg.greeter.monitors}${
          lib.concatStrings (lib.mapAttrsToList (name: value: "env = ${name},${value}\n") cursorEnv)
        }${lib.concatMapStrings (cmd: "exec-once = ${cmd}\n") startCommands}${
          lib.optionalString (cfg.greeter.keyboard.layouts != [ ]) ''
            input {
                kb_layout = ${lib.concatStringsSep "," cfg.greeter.keyboard.layouts}
                kb_options = ${cfg.greeter.keyboard.options}
            }
          ''
        }
        misc {
            disable_hyprland_logo = true
            disable_splash_rendering = true
            disable_hyprland_guiutils_check = true
        }
        ecosystem {
            no_update_news = true
            no_donation_nag = true
        }
      '';
    in
    {
      "greetd/hyprland.lua" = lib.mkIf greeterLuaCapable { text = luaConfig; };
      "greetd/hyprland.conf" = lib.mkIf (!greeterLuaCapable) { text = hyprlangConfig; };
    }
  );

  # Binary cache for Walker (speeds up builds)
  nix.settings = {
    extra-substituters = [
      "https://walker.cachix.org"
      "https://walker-git.cachix.org"
    ];
    extra-trusted-public-keys = [
      "walker.cachix.org-1:fG8q+uAaMqhsMxWjwvk0IMb4mFPFLqHjuvfwQxE4oJM="
      "walker-git.cachix.org-1:vmC0ocfPWh0S/vRAQGtChuiZBTAe4wiKDeyyXM0/7pM="
    ];
  };

  # Install packages
  environment.systemPackages = packages.systemPackages ++ [
    inputs.walker.packages.${pkgs.stdenv.hostPlatform.system}.default
    elephantCombined
  ];
  programs.direnv.enable = true;

  # nix-ld for running unpatched binaries (e.g., Python venvs with native deps)
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [ stdenv.cc.cc ];

  # Set ELEPHANT_PROVIDER_DIR globally so walker can find providers when running elephant listproviders
  environment.sessionVariables = {
    ELEPHANT_PROVIDER_DIR = "${elephantCombined}/lib/elephant/providers";
    OMARCHY_PATH = "$HOME/.local/share/omarchy";
    # Set PATH as a list (not a string) so consumers can extend it with
    # mkBefore/mkAfter without string-concatenation pitfalls. Order:
    # omarchy user scripts → nix user profiles → per-user profile → system
    # profile → current-system sw (last wins on duplicates).
    PATH = [
      "/home/${cfg.username}/.local/share/omarchy/bin"
      "/home/${cfg.username}/.nix-profile/bin"
      "/nix/profile/bin"
      "/home/${cfg.username}/.local/state/nix/profile/bin"
      "/etc/profiles/per-user/${cfg.username}/bin"
      "/nix/var/nix/profiles/default/bin"
      "/run/current-system/sw/bin"
    ];
  };

  # Raise soft fd limit (omarchy install/config/increase-fd-limit.sh equivalent)
  systemd.settings.Manager.DefaultLimitNOFILESoft = 65536;

  # Elephant systemd service
  systemd.user.services.elephant = {
    description = "Elephant launcher backend";
    wantedBy = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "simple";
      ExecStart = "${elephantCombined}/bin/elephant";
      Restart = "on-failure";
      RestartSec = 3;
    };
    environment = {
      ELEPHANT_PROVIDER_DIR = "${elephantCombined}/lib/elephant/providers";
    };
  };

  # Network service discovery and file manager network browsing
  # (Arch provides these implicitly with most desktop setups)
  services.avahi = {
    enable = true;
    nssmdns4 = true;
    nssmdns6 = true;
    browseDomains = [ "local" ];
    openFirewall = true;
    publish = {
      enable = true;
      addresses = true;
      workstation = true;
    };
  };
  services.gvfs.enable = true;

  # Printing support (CUPS stack - matches Omarchy's cups/cups-browsed/cups-filters/cups-pdf)
  services.printing = {
    enable = true;
    browsing = true;
  };

  # Power management profiles (performance/balanced/power-saver)
  services.power-profiles-daemon.enable = true;

  # Credential storage for apps (gnome-keyring).
  # PAM unlocks the login keyring at session start. The secrets component
  # (org.freedesktop.secrets DBus API) is needed by Electron's safeStorage
  # (used by teams-for-linux, VS Code, etc. for token encryption). On GNOME
  # the session manager handles this; under Hyprland/UWSM we ensure it via
  # a systemd user service that starts before the graphical session.
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.greetd.enableGnomeKeyring = true;

  systemd.user.services.gnome-keyring-secrets = {
    description = "GNOME Keyring secrets component";
    wantedBy = [ "graphical-session.target" ];
    before = [ "graphical-session.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.gnome-keyring}/bin/gnome-keyring-daemon --start --components=secrets";
      Restart = "on-failure";
      RestartSec = 5;
    };
  };

  # Networking
  services.resolved.enable = true;
  hardware.bluetooth.enable = true;

  # iwd is always available (required by impala TUI and omarchy app launchers)
  networking.wireless.iwd.enable = true;

  networking = {
    networkmanager = {
      enable = true;

      # wifi.backend = "nm-iwd": NM manages WiFi through iwd backend.
      #   NM registers as iwd's D-Bus netconfig agent. Use standard
      #   desktop WiFi controls (nm-applet, nmtui).
      # wifi.backend = "standalone-iwd": iwd runs independently for WiFi.
      #   NM ignores wlan0. impala/iwctl talk directly to iwd. iwd
      #   handles its own DHCP and DNS via systemd-resolved.
      wifi.backend = lib.mkIf (cfg.wifi.backend != "standalone-iwd") "iwd";
      unmanaged = lib.mkIf (cfg.wifi.backend == "standalone-iwd") [ "interface-name:wlan0" ];
    };
  };

  # Prevent NixOS from enabling wpa_supplicant when NM uses default backend
  # (standalone-iwd mode). The NM module sets wireless.enable = true for
  # wpa_supplicant, which conflicts with iwd's assertion. We force it off.
  networking.wireless.enable = lib.mkIf (cfg.wifi.backend == "standalone-iwd") (lib.mkForce false);

  # iwd standalone mode: enable iwd's built-in DHCP and DNS integration
  # with systemd-resolved (NM's netconfig agent is not registered).
  networking.wireless.iwd.settings = lib.mkIf (cfg.wifi.backend == "standalone-iwd") {
    General.EnableNetworkConfiguration = true;
    Network.NameResolvingService = "systemd";
  };

  fonts.packages = with pkgs; [
    noto-fonts
    noto-fonts-color-emoji
    nerd-fonts.caskaydia-mono
    nerd-fonts.jetbrains-mono

    # Omarchy icon font (U+E900 logo glyph) — required at system level so
    # fontconfig picks it up for waybar, walker, and other system services.
    (pkgs.stdenvNoCC.mkDerivation {
      name = "omarchy-font";
      src = ../../config;
      dontUnpack = true;
      installPhase = ''
        mkdir -p $out/share/fonts/truetype
        cp $src/omarchy.ttf $out/share/fonts/truetype/omarchy.ttf
      '';
    })
  ];
}
