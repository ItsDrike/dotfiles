-- Signal UWSM once Hyprland has loaded its configuration. Graphical-session
-- lifecycle and application autostart otherwise remain UWSM/systemd concerns
hl.on("hyprland.start", function()
    hl.exec_cmd("uwsm finalize")
end)

-- Reapply profile-dependent settings after Hyprland finishes a config reload.
-- The service also applies the current profile when the session starts.
hl.on("config.reloaded", function()
    hl.exec_cmd("systemctl --user kill --kill-whom=main --signal=HUP power-profile-actions.service 2>/dev/null")
end)
