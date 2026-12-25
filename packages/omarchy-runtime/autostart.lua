-- Derived from Omarchy 4.6.3's default/hypr/autostart.lua.
--
-- 4.6.3 starts the shell, runs its first-login provisioning and runs the
-- post-boot hook from here. None of that belongs in this session: the shell is
-- a systemd unit and must stay the only one, the provisioning is Arch
-- first-login machinery (pacman, /usr paths, region app installs) that must not
-- touch a NixOS home, and the host already runs the post-boot hook from its own
-- omarchy-post-boot unit, so running it here too would fire every hook twice.
hl.on("hyprland.start", function()
  hl.exec_cmd("dbus-update-activation-environment --systemd --all")

  -- The clipboard history plugin reads a persistent selection owner.
  hl.exec_cmd("wl-clip-persist --clipboard regular")
  hl.exec_cmd("omarchy-powerprofiles-init")
  hl.exec_cmd("omarchy-hyprland-software-rendering")
  hl.exec_cmd(o.launch("omarchy-hyprland-monitor-watch"))

  -- Encrypted drives unlock with their keyfile or ask for their password in
  -- the shell; the watcher is deferred so it does not compete for the first
  -- frame.
  hl.exec_cmd("sleep 2 && " .. o.launch("omarchy-drive-automount"))
end)
