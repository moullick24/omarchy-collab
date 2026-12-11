-- Collab (installed by ~/Work/collab/install.sh; loaded from hyprland.lua).

-- Your own live view of what you share goes to workspace 5, fullscreen, without
-- stealing focus. Only the "Collab watch" view matches, not a viewer you use to
-- connect to someone else.
o.window({ title = "^Collab watch - TigerVNC$" }, { workspace = "5 silent", fullscreen = true })

o.bind("SUPER + CTRL + S", "Collab: share an app / manage session", "share")
o.bind("SUPER + CTRL + J", "Collab: connect to a colleague", "share connect")
o.bind("SUPER + CTRL + 5", "Collab: take control / view only", "share toggle-control")
