-- Layout & Layer Rules (Liquid Glass Compositor Integration)
hl.config({
	dwindle = {
		preserve_split = true,
		smart_split = false,
	},
	master = {
		new_status = "master",
	},
})

-- Dynamic Island: QML handles morph animations; Hyprland applies backdrop blur
-- per-pixel with ignore_alpha = 0.14 so transparent areas and subtle outer shadow rings
-- (<= 0.12 alpha) remain unblurred while the liquid-glass pill blurs along rounded edges.
hl.layer_rule({
	name = "minimal-island-glass",
	match = { namespace = "^minimal-island$" },
	blur = true,
	ignore_alpha = 0.14,
	no_anim = true,
	animation = "none",
})

-- General Quickshell fallback layer rule
hl.layer_rule({
	name = "quickshell-blur",
	match = { namespace = "^quickshell$" },
	blur = true,
	ignore_alpha = 0.14,
})

-- Rofi launcher liquid-glass layer
hl.layer_rule({
	name = "rofi-popup",
	match = { namespace = "^rofi$" },
	blur = true,
	ignore_alpha = 0.08,
	animation = "fade",
	dim_around = true,
})

-- SwayNC liquid-glass layers
hl.layer_rule({
	name = "swaync-glass",
	match = { namespace = "^(swaync-control-center|swaync-notification-window)$" },
	blur = true,
	ignore_alpha = 0.08,
})

-- Screenshot region selector should appear instantly
hl.layer_rule({
	name = "slurp-instant",
	match = { namespace = "^selection$" },
	no_anim = true,
	animation = "none",
})

-- Terminal slight translucency (combined with Kitty background_opacity)
hl.window_rule({
	name = "kitty-glass",
	match = { class = "^kitty$" },
	opacity = "0.96 0.90",
})

-- Compact centered floating terminal for Omarchy-style package installer/remover
hl.window_rule({
	name = "minimal-pkg-floating",
	match = { class = "^minimal-pkg-manager$" },
	float = true,
	center = true,
	size = "820 480",
})
