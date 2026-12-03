# Hyprland is the Wayland compositor for graphical sessions.
AddPackage hyprland

# Hyprland-native screen locker; its user configuration is managed by Chezmoi.
AddPackage hyprlock

# Resume hook for refreshing the blue-light filter after sleep.
AddPackage hypridle
CreateLink \
  /etc/systemd/user/graphical-session.target.wants/hypridle.service \
  /usr/lib/systemd/user/hypridle.service
CopyFile /etc/systemd/user/hypridle.service.d/10-uwsm.conf

# Lightweight Hyprland-native wallpaper daemon. Its user configuration and
# UWSM-managed service are deployed through Chezmoi.
AddPackage hyprpaper

# Blue-light filter started with the graphical session.
AddPackage hyprsunset
CreateLink \
  /etc/systemd/user/graphical-session.target.wants/hyprsunset.service \
  /usr/lib/systemd/user/hyprsunset.service
CopyFile /etc/systemd/user/hyprsunset.service.d/10-uwsm.conf

# Color picker and Hyprland screenshot helper.
AddPackage hyprpicker
AddPackage grimblast-git # TODO: Consider hyprscreenshot (once it has a tagged release)

# Hyprland implementation of the XDG screenshot, screencast, global-shortcut,
# and input-capture portals. Its packaged portal configuration selects this
# backend with the generic GTK fallback.
AddPackage xdg-desktop-portal-hyprland
