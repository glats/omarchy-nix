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
  wallpapers = inputs.self.packages.${system}.omarchy-themes-backgrounds;

  # omarchy.quattro.shell.style used to reach the shell only as the Nix-owned
  # ~/.local/state/omarchy/current/theme/shell.toml, which theme mode stops
  # declaring. Ship it in the seeded theme instead, so the option keeps working:
  # it lands as a file the theme provides, and the renderer leaves it alone.
  declarativeStyle = (pkgs.formats.toml { }).generate "glats-shell-style.toml" cfg.shell.style;

  theme = import ./lib/quattro-theme-glats.nix {
    inherit lib pkgs;
    palette = config.colorScheme.palette;
    backgrounds = ../../config/themes/glats/backgrounds/0-black.png;
    shellStyle."shell.toml" = declarativeStyle;
  };
  themeConfig = import ./lib/quattro-theme-config.nix { inherit pkgs lib; };
  btopTheme = ".config/btop/themes/${
    if config.omarchy.theme == null then "glats" else config.omarchy.theme
  }.theme";
  seedTheme = themeConfig.seedScript {
    files =
      theme.files
      // lib.optionalAttrs (builtins.hasAttr btopTheme config.home.file) {
        "btop.theme" = config.home.file.${btopTheme}.source;
      };
    themeName = cfg.theme.name;
    themesPath = "$HOME/.config/omarchy/themes";
  };
  seedCurrent = themeConfig.seedCurrentScript { themeName = cfg.theme.name; };
  resetTheme = themeConfig.resetScript { themeName = cfg.theme.name; };
  compatLink = themeConfig.compatLinkScript;
  lockTemplate = themeConfig.lockTemplate;

  # Everything the switch needs on its PATH beyond the runtime's own bin: the
  # session-independent parts of a switch. ImageMagick draws the fallback
  # wallpaper, and the rest are the tools the switch, the template renderer and
  # the icon painter call by name.
  switchTools = with pkgs; [
    bash
    coreutils
    findutils
    gawk
    gnugrep
    gnused
    imagemagick
    jq
    util-linux
  ];
  seedCurrentWrapped = pkgs.writeShellScript "omarchy-theme-seed-current" ''
    export OMARCHY_PATH=${lib.escapeShellArg "${runtime}/share/omarchy"}
    export PATH=${lib.makeBinPath switchTools}:${lib.escapeShellArg "${runtime}/share/omarchy/bin"}:$PATH
    exec ${seedCurrent}
  '';
in
{
  config = lib.mkIf (cfg.enable && cfg.theme.enable) {
    assertions = [
      {
        assertion = cfg.theme.name == theme.themeName;
        message = "omarchy.quattro.theme.name must be \"${theme.themeName}\"; it is the only theme this module installs.";
      }
      {
        assertion = cfg.theme.enable -> cfg.theme.wallpapers;
        message = ''
          omarchy.quattro.theme.wallpapers = false would leave every theme switch
          without a still to stage, so a switch would draw one from the palette
          instead of using Omarchy's own.
        '';
      }
    ];

    home.packages = [
      resetTheme
    ]
    ++ lib.optional cfg.theme.wallpapers wallpapers;

    # Upstream keeps the official stills outside its runtime tree and defaults
    # the path to Arch's /usr/share/omarchy/themes.
    home.sessionVariables = lib.optionalAttrs cfg.theme.wallpapers {
      OMARCHY_PACKAGED_THEMES_PATH = "${wallpapers}/share/omarchy/themes";
    };
    xdg.configFile."environment.d/90-omarchy-quattro.conf".text =
      lib.optionalString cfg.theme.wallpapers ''
        OMARCHY_PACKAGED_THEMES_PATH=${wallpapers}/share/omarchy/themes
      '';
    systemd.user.services.omarchy-shell.Service.Environment = lib.mkIf cfg.shell.enable [
      "OMARCHY_PACKAGED_THEMES_PATH=${wallpapers}/share/omarchy/themes"
    ];

    # The renderer reads user templates before upstream's and skips any name
    # the theme shipped itself, so this adds hyprlock.conf to every theme and
    # still lets a theme pin its own. A lock screen whose source dangles has no
    # password field, and on a password lock that is a lockout.
    xdg.configFile."omarchy/themed/hyprlock.conf.tpl".source = lockTemplate;

    # The theme is a real directory, so a colour edit does not need a rebuild
    # and the switch can copy it without inheriting the store's modes.
    home.activation.seedQuattroTheme = lib.hm.dag.entryAfter [ "linkGeneration" ] "run ${seedTheme}";

    # Readers outside Omarchy's own commands - this repo's generated ghostty,
    # kitty, alacritty, mako, zellij, waybar, swayosd, swaybg and hyprlock
    # configs, and the consumer's hyprlock - still name the 3.x path. Upstream
    # keeps nothing there, so point it at the state directory the switch writes.
    # A link to the directory, not to ~/.config/omarchy/themes/<name>: the
    # switch replaces the theme directory in place, and a link to the old tree
    # would keep every one of those readers on the theme before the switch.
    home.activation.linkQuattroThemeCompat =
      lib.hm.dag.entryBetween
        [ "reloadSystemd" ]
        [
          "linkGeneration"
          "seedQuattroCurrentTheme"
        ]
        "run ${compatLink}";

    # Select it once. Ordering after linkGeneration is what makes the migration
    # from the old store links work: linkGeneration removes the three links this
    # module used to declare, and the switch then fills the directory they left.
    home.activation.seedQuattroCurrentTheme =
      lib.hm.dag.entryBetween
        [ "reloadSystemd" ]
        [
          "linkGeneration"
          "seedQuattroTheme"
        ]
        "run ${seedCurrentWrapped}";
  };
}
