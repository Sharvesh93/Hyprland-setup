-- Hyprland Look & Feel: Minimal, Liquid-Glass, Tight Gaps, Thin Borders
local ok, colors = pcall(require, "colors")
if not ok or type(colors) ~= "table" then
	colors = {
		active_border = "rgba(b59790cc)",
		inactive_border = "rgba(453e3d66)",
	}
end

hl.config({
	general = {
		gaps_in = 4,
		gaps_out = 8,
		border_size = 1,
		layout = "dwindle",
		resize_on_border = true,
		extend_border_grab_area = 8,
		col = {
			active_border = colors.active_border or "rgba(b59790cc)",
			inactive_border = colors.inactive_border or "rgba(453e3d66)",
		},
	},

	decoration = {
		rounding = 10,
		rounding_power = 2,

		active_opacity = 0.98,
		inactive_opacity = 0.92,

		shadow = {
			enabled = true,
			range = 14,
			render_power = 3,
			color = "rgba(00000044)",
		},

		blur = {
			enabled = true,
			size = 5,
			passes = 2,
			new_optimizations = true,
			xray = false,
			contrast = 1.0,
			brightness = 0.85,
			vibrancy = 0.22,
			vibrancy_darkness = 0.25,
			noise = 0.015,
			popups = true,
			special = true,
		},
	},
})
