import QtQuick
import Quickshell
import Quickshell.Io
import "services"
import "components"
import "island"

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

    // Primary Dynamic Island IPC: `qs ipc call island <action> [panel]`
    IpcHandler {
        target: "island"

        function toggle(panel: string) {
            island.toggle(panel || "settings")
        }

        function open(panel: string) {
            island.open(panel || "settings")
        }

        function close() {
            island.collapse()
        }

        function refreshTheme() {
            themeService.refreshColors()
        }
    }

    // Preserved wallpaper IPC for existing keybindings (`Super+W`, `Super+Tab`).
    IpcHandler {
        target: "wallpaper"

        function toggle() {
            island.toggle("wallpapers")
        }

        function open() {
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
            island.toggle("themes")
        }

        function apply(themeId: string) {
            themeService.applyTheme(themeId)
        }
    }
}
