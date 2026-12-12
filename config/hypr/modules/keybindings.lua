-- =========================================================================
-- VARIABLES
-- =========================================================================
local mainMod = "SUPER"
local launchApp = "~/.config/hypr/scripts/launch-app.sh"
local screenshot = "~/.config/hypr/scripts/screenshot.sh"

-- =========================================================================
-- SYSTEM & SESSION
-- =========================================================================
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd("sh -c 'pidof hyprlock >/dev/null || hyprlock'"))
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd("bash ~/.config/rofi/scripts/powermenu.sh"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("hyprctl dispatch exit"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("hyprctl dispatch exit"))
hl.bind(mainMod .. " + SHIFT + A", hl.dsp.exec_cmd("code"))
hl.bind(mainMod .. " + SHIFT + O", hl.dsp.exec_cmd("obsidian"))
hl.bind(mainMod .. " + SHIFT + CTRL + SPACE", hl.dsp.exec_cmd("steam"))

-- =========================================================================
-- QUICKSHELL DYNAMIC ISLAND & LAUNCHERS
-- =========================================================================
hl.bind(mainMod .. " + Space", hl.dsp.exec_cmd("qs ipc call launcher toggle"))
hl.bind(mainMod .. " + SHIFT + Space", hl.dsp.exec_cmd("qs ipc call island toggle themes"))
hl.bind(mainMod .. " + CTRL + Space", hl.dsp.exec_cmd("qs ipc call island toggleBarMode"))
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call island toggle wallpapers"))
hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("qs ipc call shortcuts toggle"))
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd("qs ipc call island toggle settings"))
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd("swaync-client -t"))
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("bash ~/.config/rofi/scripts/clipboard.sh"))

-- =========================================================================
-- APPLICATIONS (Auto-detected via launch-app.sh)
-- =========================================================================
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(launchApp .. " terminal"))
hl.bind(mainMod .. " + SHIFT + RETURN", hl.dsp.exec_cmd(launchApp .. " browser"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(launchApp .. " files"))

-- Screenshots
hl.bind("Print", hl.dsp.exec_cmd(screenshot .. " area"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd(screenshot .. " area"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd(screenshot .. " full"))

-- Display mirror helper
hl.bind(mainMod .. " + U", hl.dsp.exec_cmd("hyprctl keyword monitor HDMI-A-1,preferred,auto,1,mirror,eDP-1"))

-- =========================================================================
-- PACKAGE MANAGEMENT (Omarchy-style Floating Fuzzy Workflows)
-- =========================================================================
hl.bind(mainMod .. " + ALT + I", hl.dsp.exec_cmd("~/.local/bin/pkg-install --terminal"))
hl.bind(mainMod .. " + ALT + U", hl.dsp.exec_cmd("~/.local/bin/pkg-remove --terminal"))

-- =========================================================================
-- WINDOW MANAGEMENT
-- =========================================================================
hl.bind(mainMod .. " + W", hl.dsp.window.close())
hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + J", hl.dsp.layout("togglesplit"))
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + Y", hl.dsp.window.float({ action = "toggle" }))

-- Move Focus
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))

-- Swap Windows
hl.bind("SUPER + SHIFT + Left", hl.dsp.window.swap({ direction = "left" }))
hl.bind("SUPER + SHIFT + Right", hl.dsp.window.swap({ direction = "right" }))
hl.bind("SUPER + SHIFT + Up", hl.dsp.window.swap({ direction = "up" }))
hl.bind("SUPER + SHIFT + Down", hl.dsp.window.swap({ direction = "down" }))

-- Mouse Actions (Move/Resize)
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- =========================================================================
-- WORKSPACES
-- =========================================================================
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- =========================================================================
-- MEDIA & HARDWARE (Available even when locked)
-- =========================================================================
hl.bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),
    { locked = true, repeating = true }
)
hl.bind(
    "XF86AudioMicMute",
    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),
    { locked = true, repeating = true }
)

hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"), { locked = true, repeating = true })
