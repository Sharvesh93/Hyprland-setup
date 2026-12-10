hl.on("hyprland.start", function()
	-- Propagate Wayland environment to systemd/DBus user services & portals
	hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP")
	hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP")

	-- Stop any legacy Waybar instance before starting QuickShell
	hl.exec_cmd("sh -c 'pkill -x waybar >/dev/null 2>&1 || true'")

	-- Polkit authentication agent
	hl.exec_cmd("sh -c 'systemctl --user start hyprpolkitagent >/dev/null 2>&1 || /usr/lib/hyprpolkitagent/hyprpolkitagent >/dev/null 2>&1 || /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 >/dev/null 2>&1 || true'")

	-- Wallpaper daemon and active theme/wallpaper restoration
	hl.exec_cmd("awww-daemon --no-cache")
	hl.exec_cmd("~/.local/bin/theme-ctl init")

	-- Primary QuickShell Dynamic Island interface
	hl.exec_cmd("qs -n -p ~/.config/quickshell/shell.qml")

	-- Notification daemon & idle manager
	hl.exec_cmd("swaync")
	hl.exec_cmd("hypridle")

	-- Clipboard history watchers
	hl.exec_cmd("wl-paste --type text --watch cliphist store")
	hl.exec_cmd("wl-paste --type image --watch cliphist store")

	-- Cursor theme
	hl.exec_cmd("hyprctl setcursor Adwaita 22")
end)
