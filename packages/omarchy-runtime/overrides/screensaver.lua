-- Fullscreen screensaver.
-- 4.6.3 hands the screensaver to an Arch layer-shell package, so upstream
-- removed these rules with the terminal launcher they existed for. This fork
-- keeps that launcher (see overrides/omarchy-launch-screensaver), whose windows
-- are ordinary toplevels: with no rule they open as normal windows, below the
-- bar. Restore upstream's rules for the class it still sets.
o.window("org.omarchy.screensaver", { fullscreen = true })
o.window("org.omarchy.screensaver", { float = true })
o.window("org.omarchy.screensaver", { animation = "slide" })
