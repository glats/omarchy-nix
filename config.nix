lib: {
  omarchyOptions = {
    username = lib.mkOption {
      type = lib.types.str;
      description = "Main user's username (system login name)";
      example = "alice";
    };
    full_name = lib.mkOption {
      type = lib.types.str;
      description = "Main user's full name";
    };
    email_address = lib.mkOption {
      type = lib.types.str;
      description = "Main user's email address";
    };
    theme = lib.mkOption {
      type = lib.types.enum [
        "tokyo-night"
        "kanagawa"
        "everforest"
        "catppuccin"
        "catppuccin-latte"
        "rose-pine"
        "rose-pine-dawn"
        "rose-pine-moon"
        "nord"
        "gruvbox"
        "gruvbox-light"
        "flexoki-light"
        "matte-black"
        "ethereal"
        "hackerman"
        "osaka-jade"
        "ristretto"
        "miasma"
        "vantablack"
        "white"
        "retro-82"
        "lumon"
        "glats"
      ];
      default = "tokyo-night";
      description = "Theme to use for Omarchy configuration";
    };
    rotate_on_start = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Advance wallpaper to next image on every Hyprland session start";
    };
    primary_font = lib.mkOption {
      type = lib.types.str;
      default = "Liberation Sans 11";
    };
    fonts = lib.mkOption {
      type = lib.types.submodule {
        options = {
          alacritty = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for alacritty terminal";
          };
          ghostty = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for ghostty terminal";
          };
          hyprlock = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for hyprlock screen locker";
          };
          kitty = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for kitty terminal";
          };
          mako = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for mako notifications";
          };
          rofi = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for rofi launcher";
          };
          swayosd = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for swayosd on-screen display";
          };
          walker = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for walker launcher";
          };
          waybar = lib.mkOption {
            type = lib.types.str;
            default = "monospace";
            description = "Font family for waybar status bar";
          };
        };
      };
      default = { };
      description = "Per-component font family configuration";
    };
    vscode_settings = lib.mkOption {
      type = lib.types.attrs;
      default = { };
    };
    monitors = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    scale = lib.mkOption {
      type = lib.types.int;
      default = 2;
      description = "Display scale factor (1 for 1x displays, 2 for 2x displays)";
    };
    browser = lib.mkOption {
      type = lib.types.enum [
        "chromium"
        "brave"
      ];
      default = "chromium";
      description = "Browser to use for web browsing";
    };
    terminal = lib.mkOption {
      type = lib.types.enum [
        "ghostty"
        "alacritty"
        "kitty"
      ];
      default = "ghostty";
      description = "Terminal emulator to use";
    };
    office_suite = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable LibreOffice office suite";
          };
        };
      };
      default = { };
      description = "Office suite configuration";
    };
    gaming = lib.mkOption {
      type = lib.types.submodule (
        { config, ... }:
        {
          options = {
            enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Enable gaming support umbrella (Steam, controllers, GPU 32-bit libs default-on; opt-in for Heroic/Lutris/Moonlight/Retroarch/Xbox Cloud/GeForce Now).";
            };
            steam.enable = lib.mkOption {
              type = lib.types.bool;
              default = config.enable;
              description = "Install Steam with Proton-GE, Remote Play, and dedicated server firewall openings.";
            };
            heroic.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Install Heroic Games Launcher (Epic / GOG / Amazon Prime).";
            };
            lutris.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Install Lutris with Wine/Winetricks (Battle.net is added through Lutris install scripts at runtime).";
            };
            moonlight.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Install Moonlight game streaming client.";
            };
            retroarch.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Install RetroArch with assets and a default selection of libretro cores.";
            };
            xboxCloud.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Install Xbox Cloud Gaming web app launcher.";
            };
            geforceNow.enable = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "Install GeForce NOW web app launcher.";
            };
            xboxControllers.enable = lib.mkOption {
              type = lib.types.bool;
              default = config.enable;
              description = "Enable Xbox controller support (xone, xpadneo, udev rules).";
            };
            gpuLib32.enable = lib.mkOption {
              type = lib.types.bool;
              default = config.enable;
              description = "Enable 32-bit graphics libraries (required by many games).";
            };
          };
        }
      );
      default = { };
      description = "Gaming configuration";
    };
    nvidia = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable NVIDIA GPU support with proprietary drivers";
          };
        };
      };
      default = { };
      description = "NVIDIA GPU configuration";
    };
    quick_app_bindings = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = "A list of single keystroke key bindings to launch common apps.";
      default = [
        # Web apps - using plain SUPER for frequently used apps
        "SUPER, A, ChatGPT, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp chatgpt https://chatgpt.com"
        "SUPER SHIFT, A, Grok, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp grok https://grok.com"
        "SUPER SHIFT, C, Calendar, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp 'hey.*calendar' https://app.hey.com/calendar/weeks/"
        "SUPER, E, HEY Email, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp hey https://app.hey.com"
        "SUPER, Y, YouTube, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp youtube https://youtube.com/"
        "SUPER SHIFT, G, WhatsApp, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp whatsapp https://web.whatsapp.com/"
        "SUPER SHIFT, X, X (Twitter), exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus-webapp 'x.com' https://x.com/"

        # Core apps - using SUPER SHIFT to avoid conflicts with tiling keys
        "SUPER, RETURN, Terminal, exec, $terminal"
        "SUPER ALT, RETURN, Tmux, exec, $terminal tmux new"
        "SUPER SHIFT, RETURN, Browser, exec, $browser"
        "SUPER SHIFT, F, File manager, exec, $fileManager"
        "SUPER SHIFT, B, Web browser, exec, $browser"
        "SUPER SHIFT, M, Music player, exec, $music"
        "SUPER SHIFT, N, Neovim, exec, $terminal -e nvim"
        "SUPER SHIFT, T, Top, exec, $terminal -e btop"
        "SUPER SHIFT, D, Lazy Docker, exec, $terminal -e lazydocker"
        "SUPER SHIFT, I, Messenger, exec, $messenger"
        "SUPER SHIFT, O, Obsidian, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus obsidian 'obsidian --disable-gpu'"
        "SUPER, SLASH, Password manager, exec, $passwordManager"
        "SUPER, R, Calculator, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus gnome-calculator gnome-calculator"
        # Uncomment if gaming.enable = true (changed from SUPER, S to avoid scratchpad conflict):
        # "SUPER SHIFT, S, Steam, exec, ~/.local/share/omarchy/bin/omarchy-launch-or-focus steam steam"
      ];
    };
    seamless_boot = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable seamless boot experience with Plymouth and auto-login";
          };
          username = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "Username for auto-login. If not set, uses omarchy.username.";
            example = "dhh";
          };
          plymouth_theme = lib.mkOption {
            type = lib.types.str;
            default = "omarchy";
            description = "Plymouth theme to use for boot splash";
          };
          silent_boot = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable silent boot (suppress kernel messages)";
          };
        };
      };
      default = { };
      description = "Seamless boot configuration options";
    };
    greeter = lib.mkOption {
      type = lib.types.submodule {
        options = {
          type = lib.mkOption {
            type = lib.types.enum [
              "tuigreet"
              "regreet"
            ];
            default = "tuigreet";
            description = ''
              Greeter backend for greetd when seamless_boot is disabled.
              'tuigreet' uses the TUI; 'regreet' runs the GTK greeter inside a
              minimal Hyprland session so the user's keyboard layout toggle is
              available at the login screen.
            '';
          };
          keyboard = lib.mkOption {
            type = lib.types.submodule {
              options = {
                layouts = lib.mkOption {
                  type = lib.types.listOf lib.types.str;
                  default = [ ];
                  description = "Keyboard layouts (XKB names) exposed at the greeter screen. Comma-joined into Hyprland's `kb_layout`. Leave empty to let the host set its own.";
                };
                options = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                  description = "XKB options (layout toggle, compose key, etc.) for the greeter Hyprland session. Passed to Hyprland's `kb_options`. Leave empty to let the host set its own.";
                };
              };
            };
            default = { };
            description = "Keyboard configuration for the greeter Hyprland session. Only used when type = 'regreet'.";
          };

          monitors = lib.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = ''
              Monitor lines for the greeter Hyprland session.
              Each entry is a full `monitor =` spec (e.g. `desc:...,1920x1080@60,0x0,1`).
              When populated, eDP-1 is disabled and only these monitors are shown.
              Leave empty to let Hyprland auto-detect all outputs.
            '';
            example = [ "desc:Lenovo G24-10...,1920x1080@60,0x0,1" ];
          };

          focusMonitor = lib.mkOption {
            type = lib.types.str;
            default = "";
            example = "LEN G24";
            description = ''
              Description substring of the monitor that should host the
              greeter form when the host is docked.  The greeter startup
              script matches this substring against the `description` field
              of `hyprctl monitors -j` (using `jq contains`), disables all
              other external outputs, and launches the greeter on the
              single remaining monitor.

              Leave empty (the default) to keep the current behaviour:
              the greeter appears on the first external output, or on
              eDP-1 when no externals are connected.
            '';
          };

          cursor = lib.mkOption {
            type = lib.types.submodule {
              options = {
                theme = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                  description = "Cursor theme name for the greeter. Set via XCURSOR_THEME env var. Leave empty to use system default.";
                };
                size = lib.mkOption {
                  type = lib.types.ints.positive;
                  default = 24;
                  description = "Cursor size for the greeter. Set via XCURSOR_SIZE + HYPRCURSOR_SIZE env vars.";
                };
              };
            };
            default = { };
            description = "Cursor configuration for the greeter Hyprland session.";
          };

          wayvnc = lib.mkOption {
            type = lib.types.submodule {
              options = {
                enable = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                  description = "Enable wayvnc in the greeter Hyprland session (pre-login VNC).";
                };
                address = lib.mkOption {
                  type = lib.types.str;
                  default = "0.0.0.0";
                  description = "Address wayvnc binds to inside the greeter session.";
                };
                port = lib.mkOption {
                  type = lib.types.port;
                  default = 5900;
                  description = "TCP port for greeter wayvnc.";
                };
                enable_pam = lib.mkOption {
                  type = lib.types.bool;
                  default = true;
                  description = "Enable PAM authentication for greeter wayvnc (validates VNC credentials against the host's PAM stack).";
                };
                output = lib.mkOption {
                  type = lib.types.str;
                  default = "";
                  description = "WayVNC output to capture. Empty = default (captures focused output). Example: DP-3";
                };
              };
            };
            default = { };
            description = "wayvnc configuration for the greeter Hyprland session (pre-login VNC).";
          };
          layoutIndicator = lib.mkOption {
            type = lib.types.submodule {
              options = {
                enable = lib.mkEnableOption "keyboard layout indicator in greeter (uses hyprctl notify)";
              };
            };
            default = { };
            description = "Keyboard layout indicator for the greeter Hyprland session using hyprctl notify. Only takes effect when greeter.type = 'regreet'.";
          };
        };
      };
      default = { };
      description = "Greeter configuration for the greetd login screen";
    };
    light_theme_detection = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable automatic light/dark theme switching based on theme/light.mode file";
          };
          light_theme_mappings = lib.mkOption {
            type = lib.types.attrsOf lib.types.str;
            default = {
              "tokyo-night" = "catppuccin-latte";
              "kanagawa" = "rose-pine-dawn";
              "everforest" = "gruvbox-light";
              "catppuccin" = "catppuccin-latte";
              "rose-pine" = "rose-pine-dawn";
              "rose-pine-moon" = "rose-pine-dawn";
              "nord" = "gruvbox-light";
              "gruvbox" = "gruvbox-light";
            };
            description = "Mapping of dark themes to their light counterparts";
          };
        };
      };
      default = { };
      description = "Light theme detection configuration";
    };
    fido2_auth = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable FIDO2/WebAuthn authentication support";
          };
          sudo_auth = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable FIDO2 authentication for sudo commands";
          };
          fingerprint_support = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable fingerprint authentication support";
          };
        };
      };
      default = { };
      description = "FIDO2 and biometric authentication configuration";
    };
    firewall = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable firewall protection";
          };
          docker_protection = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable Docker container firewall protection";
          };
          allow_ssh = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Allow SSH connections";
          };
          allow_dev_ports = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Allow common development ports (3000, 4000, 5000, 8000, 8080, 9000)";
          };
          allowed_tcp_ports = lib.mkOption {
            type = lib.types.listOf lib.types.port;
            default = [ ];
            description = "Additional TCP ports to allow";
          };
          allowed_udp_ports = lib.mkOption {
            type = lib.types.listOf lib.types.port;
            default = [ ];
            description = "Additional UDP ports to allow";
          };
        };
      };
      default = { };
      description = "Firewall and security configuration";
    };
    hyprland = lib.mkOption {
      type = lib.types.submodule {
        options = {
          lidSwitch = lib.mkOption {
            type = lib.types.submodule {
              options = {
                enable = lib.mkOption {
                  type = lib.types.bool;
                  default = true;
                  description = "Whether omarchy manages lid-switch monitor toggles. Disable if you provide custom lid-switch bindings.";
                };
              };
            };
            default = { };
            description = "Lid-switch monitor toggle configuration";
          };
        };
      };
      default = { };
      description = "Hyprland-specific configuration";
    };
    voxtype = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable Voxtype voice dictation support";
          };
        };
      };
      default = { };
      description = "Voxtype voice dictation configuration";
    };
    wifi = lib.mkOption {
      type = lib.types.submodule {
        options = {
          backend = lib.mkOption {
            type = lib.types.enum [
              "nm-iwd"
              "standalone-iwd"
            ];
            default = "nm-iwd";
            description = ''
              WiFi management backend mode:

              - `"nm-iwd"` (default): NetworkManager manages WiFi through the iwd
                D-Bus backend. NM handles connections, DHCP, and DNS. Use standard
                desktop WiFi controls (nm-applet, nmtui, nmcli). Impala won't work
                because NM registers as iwd's netconfig agent.

              - `"standalone-iwd"`: iwd runs independently for WiFi. NM ignores
                wlan0 and handles ethernet/Docker. iwd manages its own DHCP and
                DNS (via systemd-resolved). Impala works because NM doesn't
                interfere with iwd's D-Bus interface.
            '';
            example = "standalone-iwd";
          };
        };
      };
      default = { };
      description = "WiFi management configuration";
    };
    hardware = lib.mkOption {
      type = lib.types.submodule {
        options = {
          asus_b9406.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Apply ASUS ExpertBook B9406 (Panther Lake / Xe3) workarounds: panel-replay/dpcd-backlight kernel params and Pixart 093A:4F05 touchpad libinput quirk.";
          };
          asus_z13.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "ASUS ROG Flow Z13 (GZ302) detachable keyboard touchpad fix (mark touchpad as internal so libinput dwt pairs it with the keyboard).";
          };
          intel_ptl_fred.enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable Intel Panther Lake Flexible Return and Event Delivery (fred=on kernel parameter).";
          };
        };
      };
      default = { };
      description = "Hardware-specific workarounds (off by default; enable per machine).";
    };
    wayvnc = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable wayvnc — VNC server for wlroots-based Wayland compositors (screen capture via wlroots screencopy, VeNCrypt + PAM auth).";
          };
          port = lib.mkOption {
            type = lib.types.port;
            default = 5900;
            description = "TCP port for wayvnc to listen on (default 5900 = VNC display :0).";
          };
          enable_pam = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Enable PAM authentication (validates VNC credentials against the host's PAM stack). Required for VeNCrypt/TLS auth.";
          };
          output = lib.mkOption {
            type = lib.types.str;
            default = "";
            description = "Output to capture. Empty = focused output (default). Example: DP-3";
          };
        };
      };
      default = { };
      description = "wayvnc VNC server configuration for Wayland compositors";
    };
    fcitx5 = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Enable fcitx5 input method with IME support for accented characters and multi-layout switching. Requires removing compose:caps from Hyprland input options.";
          };
        };
      };
      default = { };
      description = "Fcitx5 input method configuration";
    };
    quattro = lib.mkOption {
      type = lib.types.submodule {
        options = {
          enable = lib.mkEnableOption "the Quattro v4 runtime and assets";
          apps = lib.mkOption {
            type = lib.types.submodule {
              options = {
                enable = lib.mkEnableOption "Omarchy's own apps";
              };
            };
            default = { };
            description = ''
              Packages Omarchy's apps: Files, Viewer, Write, Calculator, Plain,
              Cut, Signed, Hype and Monologue. Files is exposed as
              `omarchy-folio`, because nixpkgs' own `folio` is an unrelated
              notes app; its binary, desktop entry and xdg-desktop-portal name
              stay upstream's. Upstream binds omacalc to SUPER+SHIFT+Q and
              XF86Calculator and omawrite to SUPER+SHIFT+W, and has no keys for
              the rest. Folders still open through omarchy-launch-files, which
              points at Nautilus until the new Files is accepted.
            '';
          };
          shell = lib.mkOption {
            type = lib.types.submodule {
              options = {
                enable = lib.mkEnableOption "the native Quickshell bar and panels";
                settings = lib.mkOption {
                  type = lib.types.attrsOf lib.types.anything;
                  default = { };
                  description = ''
                    Declarative JSON-compatible contents of Quattro shell.json.
                    These are the seed values. With persistSettings off they stay
                    Nix-owned and runtime layout editing is not persistent.
                  '';
                };
                persistSettings = lib.mkOption {
                  type = lib.types.bool;
                  default = false;
                  description = ''
                    Seed shell.json as a writable file instead of linking it from
                    the Nix store, so layout edits made in the shell survive
                    activation. Seeding only fills a missing file or replaces a
                    store link; an existing writable file is never overwritten.
                    `omarchy-shell-reset` restores the current seed.
                  '';
                };
                style = lib.mkOption {
                  type = lib.types.attrsOf lib.types.anything;
                  default = { };
                  description = "Declarative TOML-compatible base theme shell.toml values.";
                };
              };
            };
            default = { };
            description = "Opt-in native Quickshell configuration.";
          };
          theme = lib.mkOption {
            type = lib.types.submodule {
              options = {
                enable = lib.mkEnableOption "Omarchy-owned theme switching";
                name = lib.mkOption {
                  type = lib.types.str;
                  default = "glats";
                  description = ''
                    The theme Omarchy switches to, installed as a writable
                    4.6.3 theme under ~/.config/omarchy/themes. It is selected
                    once, and the selection — not this option — decides what the
                    desktop shows afterwards. `omarchy-theme-reset` selects it
                    again.
                  '';
                };
                wallpapers = lib.mkOption {
                  type = lib.types.bool;
                  default = true;
                  description = ''
                    Install the official theme stills and point
                    OMARCHY_PACKAGED_THEMES_PATH at them. Upstream keeps them
                    outside its runtime tree, so without this a theme switch has
                    its background drawn from the palette instead.
                  '';
                };
              };
            };
            default = { };
            description = ''
              Opt-in Omarchy-owned theming: Home Manager stops writing the files
              inside ~/.local/state/omarchy/current/theme, seeds the configured
              theme once, and leaves the switch to Omarchy at runtime. Off, the
              theme stays Nix-owned and a switch does not survive activation.
            '';
          };
        };
      };
      default = { };
      description = "Opt-in Quattro v4 runtime integration; v3 remains the default.";
    };
    xdg = lib.mkOption {
      type = lib.types.submodule {
        options = {
          portal = {
            enable =
              lib.mkEnableOption "xdg-desktop-portal-gtk UseIn patch and Settings routing for Hyprland"
              // {
                default = true;
              };
            usein = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ "hyprland" ];
              description = ''
                Desktop tokens appended to xdg-desktop-portal-gtk's UseIn field
                via nixpkgs.overlays + substituteInPlace. Required for libadwaita
                apps to read Settings (color-scheme) on non-GNOME compositors.
              '';
              example = [
                "hyprland"
                "sway"
              ];
            };
          };
        };
      };
      default = { };
      description = "XDG desktop portal integration options";
    };
  };
}
