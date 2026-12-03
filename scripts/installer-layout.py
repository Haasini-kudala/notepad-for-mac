# Finder coordinates are measured from the top left of the 620 × 380 artwork.
files = [defines["app"]]
symlinks = {"Applications": "/Applications"}
background = defines["background"]
# Finder includes its title bar in the saved window height.
window_rect = ((120, 120), (620, 410))
icon_locations = {"Notepad.app": (166, 177), "Applications": (446, 177)}
icon_size = 120
# Finder discards the entire icon view configuration for labels above 16 points.
text_size = 16
default_view = "icon-view"
show_sidebar = False
show_toolbar = False
show_status_bar = False
show_pathbar = False
