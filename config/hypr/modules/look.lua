-- Hyprland Look & Feel: Minimal Arch Liquid Glass Edition
local ok, colors = pcall(require, "colors")
if not ok or type(colors) ~= "table" then
	colors = {
		active_border = "rgba(d8e0ee66)",
		inactive_border = "rgba(ffffff1f)",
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
			active_border = colors.active_border or "rgba(d8e0ee66)",
			inactive_border = colors.inactive_border or "rgba(ffffff1f)",
		},
	},

	decoration = {
		rounding = 12,
		rounding_power = 2,

		active_opacity = 0.98,
		inactive_opacity = 0.92,

		shadow = {
			enabled = true,
			range = 16,
			render_power = 3,
			color = "rgba(0000004a)",
		},

		blur = {
			enabled = true,
			size = 6,
			passes = 3,
			new_optimizations = true,
			xray = false,
			contrast = 1.08,
			brightness = 0.96,
			vibrancy = 0.52,
			vibrancy_darkness = 0.08,
			noise = 0.008,
			popups = true,
			special = true,
		},
	},
})
