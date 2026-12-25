-- Derived from Omarchy 4.6.3's default/hypr/autostart.lua.
--
-- Two lines are deliberately absent. `omarchy-launch-shell` would start a
-- second shell beside the `omarchy-shell` systemd unit that owns it here, so
-- exactly one shell runs. `omarchy-provision-first-run` and the queued
-- `omarchy-provision-next-boot` step are Arch first-login machinery (pacman,
-- /usr paths, region app installs) that must not touch a NixOS home.
--
-- `omarchy-hook post-boot` also stays out: the host already runs it from its
-- own omarchy-post-boot unit, and running it from both places would fire every
-- hook twice.
hl.on("hyprland.start", function()
  hl.exec_cmd("dbus-update-activation-environment --systemd --all")

  -- wl-clip-persist is not part of 4.6.3; the session keeps it because the
  -- clipboard history plugin reads a persistent selection owner.
  hl.exec_cmd("wl-clip-persist --clipboard regular")
  hl.exec_cmd("omarchy-powerprofiles-init")
  hl.exec_cmd("omarchy-hyprland-software-rendering")
  hl.exec_cmd(o.launch("omarchy-hyprland-monitor-watch"))

  -- Encrypted drives unlock with their keyfile or ask for their password in
  -- the shell; the watcher is deferred so it does not compete for the first
  -- frame.
  hl.exec_cmd("sleep 2 && " .. o.launch("omarchy-drive-automount"))
end)
