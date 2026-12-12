import QtQuick
import Quickshell
import Quickshell.Io
import "services"
import "components"
import "island"
import "launcher"
import "shortcuts"

// Entry point for `quickshell` (~/.config/quickshell/shell.qml).
ShellRoot {
    id: shell

    Motion {
        id: motionSpec
    }

    ThemeService {
        id: themeService
    }

    SystemService {
        id: systemService
    }

    DynamicIsland {
        id: island
        theme: themeService
        system: systemService
        motion: motionSpec
    }

    CommandPalette {
        id: commandPalette
        theme: themeService
        motion: motionSpec
    }

    ShortcutsOverlay {
        id: shortcutsOverlay
        theme: themeService
        motion: motionSpec
    }

    // FZF-style Liquid Glass Command Palette IPC: `qs ipc call launcher <toggle|open|close>`
    IpcHandler {
        target: "launcher"

        function toggle() {
            island.collapse()
            shortcutsOverlay.hideOverlay()
            commandPalette.togglePalette()
        }

        function open() {
            island.collapse()
            shortcutsOverlay.hideOverlay()
            commandPalette.openPalette()
        }

        function close() {
            commandPalette.hidePalette()
        }
    }

    // Keyboard Shortcut Help Center IPC: `qs ipc call shortcuts <toggle|open|close>`
    IpcHandler {
        target: "shortcuts"

        function toggle() {
            island.collapse()
            commandPalette.hidePalette()
            shortcutsOverlay.toggleOverlay()
        }

        function open() {
            island.collapse()
            commandPalette.hidePalette()
            shortcutsOverlay.openOverlay()
        }

        function close() {
            shortcutsOverlay.hideOverlay()
        }
    }

    // Primary Dynamic Island IPC: `qs ipc call island <action> [panel]`
    IpcHandler {
        target: "island"

        function toggle(panel: string) {
            shortcutsOverlay.hideOverlay()
            island.toggle(panel || "settings")
        }

        function open(panel: string) {
            shortcutsOverlay.hideOverlay()
            island.open(panel || "settings")
        }

        function close() {
            island.collapse()
        }

        function toggleBarMode() {
            island.toggleBarMode()
        }

        function refreshTheme() {
            themeService.refreshColors()
        }
    }

    // Preserved wallpaper IPC for existing keybindings (`Super+W`, `Super+Tab`).
    IpcHandler {
        target: "wallpaper"

        function toggle() {
            shortcutsOverlay.hideOverlay()
            island.toggle("wallpapers")
        }

        function open() {
            shortcutsOverlay.hideOverlay()
            island.open("wallpapers")
        }

        function close() {
            if (island.currentPanel === "wallpapers") island.collapse()
        }

        function random() {
            themeService.applyRandomWallpaper()
        }

        function refresh_theme() {
            themeService.refreshColors()
        }
    }

    // Theme IPC (`Super+T`, CLI integration).
    IpcHandler {
        target: "theme"

        function toggle() {
            shortcutsOverlay.hideOverlay()
            island.toggle("themes")
        }

        function apply(themeId: string) {
            themeService.applyTheme(themeId)
        }
    }
}
