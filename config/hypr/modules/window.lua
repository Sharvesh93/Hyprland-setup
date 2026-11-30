-- Window Behavior & Utility Floating Rules
hl.window_rule({
	name = "suppress-maximize-events",
	match = { class = ".*" },
	suppress_event = "maximize",
})

hl.window_rule({
	name = "fix-xwayland-drags",
	match = {
		class = "^$",
		title = "^$",
		xwayland = true,
		float = true,
		fullscreen = false,
		pin = false,
	},
	no_focus = true,
})

local floating_classes = {
	"nm-connection-editor",
	"blueman-manager",
	"org\\.pulseaudio\\.pavucontrol",
	"pavucontrol",
	"nwg-look",
	"xdg-desktop-portal-gtk",
	"org\\.gnome\\.FileRoller",
}

for idx, cls in ipairs(floating_classes) do
	hl.window_rule({
		name = "float-utility-" .. idx,
		match = { class = "^(" .. cls .. ")$" },
		float = true,
		center = true,
	})
end
