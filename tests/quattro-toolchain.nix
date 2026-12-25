{ pkgs }:
# Hyprland 0.57.2 comes from nixpkgs, which builds it against the same glibc
# and hyprtoolkit the host's graphics drivers and portal use. The alignment
# this check used to assert (a hand-pinned GUIutils compiler, a glaze 7.x
# override) no longer exists, so it asserts what still matters: the compositor,
# the shell and the portal are all nixpkgs' own builds of the same nixpkgs.
let
  hypr = pkgs.hyprland;
  portal = pkgs.xdg-desktop-portal-hyprland;
  quickshell = pkgs.quickshell;
  libc = pkg: pkg.stdenv.cc.libc.version;
in
assert pkgs.lib.assertMsg (hypr.version == "0.57.2") "Quattro expects nixpkgs' Hyprland 0.57.2";
assert pkgs.lib.assertMsg (quickshell.version == "0.3.2") "Quattro expects nixpkgs' Quickshell 0.3.2";
assert pkgs.lib.assertMsg (libc hypr == libc portal && libc hypr == libc quickshell) (
  "Quattro's compositor, portal and shell must share one glibc"
);
assert pkgs.lib.assertMsg (pkgs.xdg-desktop-portal-hyprland != null) "Quattro requires the Hyprland portal";
pkgs.runCommand "quattro-toolchain" { } ''
  touch "$out"
''
