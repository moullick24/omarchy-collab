-- Collab (installed by install.sh; loaded from hyprland.lua).

-- Each Collab viewer gets a workspace of its own: the first empty one.
-- Your live view of what you share opens there in the background, so it never
-- pulls you away from your work. The viewer you use to connect to someone else
-- opens there and takes you to it.
o.window({ title = "^Collab watch - TigerVNC$" }, { workspace = "empty silent", fullscreen = true })
o.window({ title = "^Collab - TigerVNC$" }, { workspace = "empty", fullscreen = true })

o.bind("SUPER + CTRL + S", "Collab: share an app / manage session", "share")
o.bind("SUPER + CTRL + J", "Collab: connect to a colleague", "share connect")
o.bind("SUPER + CTRL + G", "Collab: take control / view only", "share toggle-control")
