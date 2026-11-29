# Hyprland is the Wayland compositor for graphical sessions.
AddPackage hyprland

# Hyprland-native screen locker; its user configuration is managed by Chezmoi.
AddPackage hyprlock

# Lightweight Hyprland-native wallpaper daemon. Its user configuration and
# UWSM-managed service are deployed through Chezmoi.
AddPackage hyprpaper

# Blue-light filter started with the graphical session.
AddPackage hyprsunset
CreateLink \
  /etc/systemd/user/graphical-session.target.wants/hyprsunset.service \
  /usr/lib/systemd/user/hyprsunset.service
CopyFile /etc/systemd/user/hyprsunset.service.d/10-uwsm.conf

# Hyprland implementation of the XDG screenshot, screencast, global-shortcut,
# and input-capture portals. Its packaged portal configuration selects this
# backend with the generic GTK fallback.
AddPackage xdg-desktop-portal-hyprland
