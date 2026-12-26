{
  lib,
  pkgs,
  palette,
  backgrounds ? null,
  shellStyle ? { },
}:

# glats as a 4.6.3 theme: one colors.toml, the shape themes/matte-black uses.
# Every key the templates read is spelled out, so nothing is derived at run
# time from a guess. The five keys the Nix module used to write are unchanged,
# and the ANSI sixteen lands on the same values the v3 generator rendered, so a
# terminal, btop and the shell keep the look they had before the switch.
#
# The values are addressed through the roles the palette's own comments give
# them: base00 background, base01 lighter background, base02 selection,
# base03 comments, base04 dark foreground, base05 default foreground,
# base06 light foreground, base07 light background, base08..base0F the accents.
let
  p = palette;
  hex = value: "#${value}";

  colors = {
    mode = "dark";

    accent = hex p.base0D;
    selection = hex p.base02;
    muted = hex p.base03;

    background = hex p.base00;
    # The palette is black at its base, so the shades its format has no room
    # for sit on the background itself.
    dark_background = hex p.base00;
    darker_background = hex p.base00;
    lighter_background = hex p.base01;

    foreground = hex p.base05;
    # base03 is the palette's "comments" grey, which is what a dimmed label is.
    dark_foreground = hex p.base03;
    light_foreground = hex p.base04;
    bright_foreground = hex p.base07;

    red = hex p.base08;
    yellow = hex p.base0A;
    orange = hex p.base09;
    green = hex p.base0B;
    cyan = hex p.base0C;
    blue = hex p.base0D;
    magenta = hex p.base0E;
    brown = hex p.base0F;

    bright_red = hex p.base09;
    bright_yellow = hex p.base0A;
    bright_green = hex p.base0B;
    bright_cyan = hex p.base0C;
    bright_blue = hex p.base0D;
    bright_magenta = hex p.base0E;
  };

  colorsToml =
    "# glats: the palette Nix installs, as a 4.6.3 theme.\n"
    + lib.concatStrings (lib.mapAttrsToList (key: value: "${key} = \"${value}\"\n") colors);
in
{
  inherit colors;

  # The name the theme is installed under, which is the directory the switch
  # finds it by.
  themeName = "glats";

  # Every file the seed installs, as a name → store path map. A file the theme
  # ships is copied into the staged theme instead of being rendered from the
  # template, which is how a theme pins a value the template would guess.
  files = {
    "colors.toml" = pkgs.writeText "glats-colors.toml" colorsToml;

    # The compositor's borders are the one thing worth pinning: the generated
    # file takes its active border from the accent and its inactive one from a
    # fixed grey, while glats has always used its accent and base01 at half
    # opacity. Rendering it here keeps the look identical.
    "hyprland.lua" = pkgs.writeText "glats-hyprland.lua" ''
      hl.config({
        general = {
          col = {
            active_border = "rgba(${p.base0D}aa)",
            inactive_border = "rgba(${p.base01}aa)",
          },
        },
        group = {
          col = {
            border_active = "rgba(${p.base0D}aa)",
            border_inactive = "rgba(${p.base01}aa)",
          },
        },
      })
    '';
  }
  // lib.optionalAttrs (backgrounds != null) {
    # The consumer's own still, so the theme does not fall back to one drawn
    # from its colours.
    "backgrounds/0-glats.png" = backgrounds;
  }
  // shellStyle;
}
