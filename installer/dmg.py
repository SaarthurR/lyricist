# The window people see when they open Lyricist.dmg: the app, an arrow, Applications. Settings for dmgbuild (MIT, not shipped).
app = defines["app"]
files = [app]
symlinks = {"Applications": "/Applications"}
icon = app + "/Contents/Resources/AppIcon.icns"
background = "installer/background.png"  # and @2x
window_rect = ((400, 300), (660, 432))  # 32 of it is the title bar
icon_locations = {"Lyricist.app": (170, 180), "Applications": (490, 180)}
icon_size, text_size = 128, 13
default_view, show_toolbar, show_sidebar, show_status_bar, show_pathbar = "icon-view", False, False, False, False
format = "ULFO"
