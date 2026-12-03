-- Permission rules are read only when Hyprland starts, not live-reloaded
hl.config({
    ecosystem = {
        enforce_permissions = true,
    },
})

-- The Hyprland XDG desktop portal is the primary method through which apps
-- should request screen sharing. This portal itself should be considered as
-- trusted and skip Hyprland's screencopy permission prompt (it contains it's
-- own per-request prompt anyway)
hl.permission({
    binary = "/usr/lib/xdg-desktop-portal-hyprland",
    type = "screencopy",
    mode = "allow",
})

-- Other apps attempting to use direct screencopy without going through the
-- portal will need explicit user confirmation from a dialog that will be shown
-- by Hyprland

-- Grim is used for taking screenshots
hl.permission({
    binary = "/usr/bin/grim",
    type = "screencopy",
    mode = "allow",
})

-- Hyprpicker samples colors from the screen
hl.permission({
    binary = "/usr/bin/hyprpicker",
    type = "screencopy",
    mode = "allow",
})

-- Allow Hyprlock to capture the screen.
-- This is mainly needed to support showing a blurred screen the background.
-- Even with this option disabled though, Hyprlock still requests this
-- permission, and uses screenopy as a buffer/cache when Hyprlock is stopping.
-- The permission isn't required, but without it, this buffer that is meant to
-- make things more seamless is a black screen, which makes the transition
-- visually disturbing. Just give it screencopy access.
hl.permission({
    binary = "/usr/bin/hyprlock",
    type = "screencopy",
    mode = "allow",
})
