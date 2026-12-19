# Finder coordinates are points from the top left, matching Background.swift.
app = defines["app"]
format = "UDZO"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/AppIcon.icns"
background = defines["background"]
window_rect = ((180, 150), (660, 420))
icon_locations = {"GitBadges.app": (145, 191), "Applications": (515, 191)}
icon_size = 112
text_size = 14
