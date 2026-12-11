"""Finder layout for dmgbuild. The installer contains no executable scripts."""

import os

root = defines["root"]
app = os.path.join(root, "ChromeTopGuard.app")
format = "UDZO"
filesystem = "HFS+"
files = [app]
symlinks = {"Applications": "/Applications"}
icon = os.path.join(app, "Contents", "Resources", "ChromeTopGuard.icns")
background = os.path.join(root, "Install.png")
window_rect = ((160, 160), (640, 380))
icon_locations = {"ChromeTopGuard.app": (155, 189), "Applications": (485, 189)}
icon_size = 108
text_size = 13
show_icon_preview = True
show_toolbar = False
show_sidebar = False
show_status_bar = False
default_view = "icon-view"
