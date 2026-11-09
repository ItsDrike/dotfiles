###############################################################################
# Laptop power monitoring and profiles
###############################################################################

# Battery and AC status over D-Bus.
AddPackage upower

# Standard power profile selection backed by supported CPU and platform drivers.
# Avoid running competing policy services such as TLP or tuned at the same time.
AddPackage power-profiles-daemon

# Optional dependency needed by the powerprofilesctl diagnostic CLI.
AddPackage python-gobject

# Battery history and the last selected profile are mutable machine state.
IgnorePath /var/lib/upower
IgnorePath /var/lib/power-profiles-daemon
