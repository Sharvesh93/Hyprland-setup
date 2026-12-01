import QtQuick
import Quickshell
import Quickshell.Io

// Manages active theme tokens, preset catalog, and wallpaper metadata via
// FileView watchers and centralized theme-ctl commands.
Scope {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
    readonly property string colorsPath: configHome + "/quickshell/themes/colors.json"
    readonly property string activeThemePath: stateHome + "/minimal-arch/active-theme"
    readonly property string repoThemeCtl: Qt.resolvedUrl("../../../scripts/theme-ctl.sh").toString().replace(/^file:\/\//, "")

    property string themeCtlBin: ""

    // Base palette tokens (Horizon fallback until colors.json loads).
    property color background: "#0c0b0c"
    property color surface: "#121012"
    property color surfaceLow: "#161416"
    property color surfaceContainer: "#1b181b"
    property color surfaceHigh: "#252125"
    property color surfaceHighest: "#312c31"
    property color primary: "#b59790"
    property color primaryContainer: "#473734"
    property color textOnPrimary: "#140f0e"
    property color secondary: "#a5a0b6"
    property color tertiary: "#87a9b0"
    property color textPrimary: "#f3f1f0"
    property color textSecondary: "#c2bcb9"
    property color outline: "#7f7674"
    property color outlineVariant: "#453e3d"
    property color error: "#c38b7b"

    // Liquid-glass layered material tokens (paired with Hyprland backdrop blur).
    readonly property color glassBg: Qt.rgba(surface.r, surface.g, surface.b, 0.30)
    readonly property color glassElevated: Qt.rgba(surface.r, surface.g, surface.b, 0.42)
    readonly property color glassDepthTint: Qt.rgba(background.r, background.g, background.b, 0.22)
    readonly property color glassTile: Qt.rgba(surfaceHigh.r, surfaceHigh.g, surfaceHigh.b, 0.26)
    readonly property color glassTileHover: Qt.rgba(surfaceHighest.r, surfaceHighest.g, surfaceHighest.b, 0.40)
    readonly property color glassBorder: Qt.rgba(1, 1, 1, 0.20)
    readonly property color glassRimBright: Qt.rgba(1, 1, 1, 0.44)
    readonly property color glassRimSoft: Qt.rgba(1, 1, 1, 0.10)
    readonly property color glassHighlight: Qt.rgba(1, 1, 1, 0.12)
    readonly property color glassShadow: Qt.rgba(0, 0, 0, 0.42)
    readonly property color accentSoft: Qt.rgba(primary.r, primary.g, primary.b, 0.24)
    readonly property color accentBorder: Qt.rgba(primary.r, primary.g, primary.b, 0.65)
    readonly property color success: tertiary
    readonly property color warning: secondary

    property string activeThemeId: "horizon"
    property string currentWallpaper: ""
    property var themes: []
    property var wallpapers: []
    property bool busy: false
    property string lastError: ""

    signal wallpaperApplied(string path)
    signal themeApplied(string themeId)

    function parseColors(raw) {
        const text = String(raw || "").trim()
        if (!text) return
        try {
            const c = JSON.parse(text)
            if (c.background) root.background = c.background
            if (c.surface) root.surface = c.surface
            if (c.surface_container_low) root.surfaceLow = c.surface_container_low
            if (c.surface_container) root.surfaceContainer = c.surface_container
            if (c.surface_container_high) root.surfaceHigh = c.surface_container_high
            if (c.surface_container_highest) root.surfaceHighest = c.surface_container_highest
            if (c.primary) root.primary = c.primary
            if (c.primary_container) root.primaryContainer = c.primary_container
            if (c.on_primary) root.textOnPrimary = c.on_primary
            if (c.secondary) root.secondary = c.secondary
            if (c.tertiary) root.tertiary = c.tertiary
            if (c.text) root.textPrimary = c.text
            if (c.text_secondary) root.textSecondary = c.text_secondary
            if (c.outline) root.outline = c.outline
            if (c.outline_variant) root.outlineVariant = c.outline_variant
            if (c.error) root.error = c.error
        } catch (e) {
            // Keep existing palette if file is mid-write.
        }
    }

    function ensureCtl() {
        if (root.themeCtlBin !== "") return true
        resolveBinProc.running = false
        resolveBinProc.running = true
        return false
    }

    function refreshColors() {
        colorsFile.reload()
        activeThemeFile.reload()
        loadThemes()
    }

    function loadThemes() {
        if (!ensureCtl()) return
        listThemesProc.command = [root.themeCtlBin, "list", "--json"]
        listThemesProc.running = false
        listThemesProc.running = true
    }

    function loadWallpapers() {
        if (!ensureCtl()) return
        listWallpapersProc.command = [root.themeCtlBin, "wallpapers-json"]
        listWallpapersProc.running = false
        listWallpapersProc.running = true
    }

    function applyTheme(themeId) {
        if (!themeId || root.busy || !ensureCtl()) return
        root.lastError = ""
        root.busy = true
        applyProc.kind = "theme"
        applyProc.targetId = themeId
        applyProc.command = [root.themeCtlBin, "apply", themeId]
        applyProc.running = false
        applyProc.running = true
    }

    function applyWallpaper(path) {
        if (!path || root.busy || !ensureCtl()) return
        root.lastError = ""
        root.busy = true
        applyProc.kind = "wallpaper"
        applyProc.targetId = path
        applyProc.command = [root.themeCtlBin, "wallpaper", path]
        applyProc.running = false
        applyProc.running = true
    }

    function applyRandomWallpaper() {
        if (root.busy || !ensureCtl()) return
        root.lastError = ""
        root.busy = true
        applyProc.kind = "wallpaper"
        applyProc.targetId = ""
        applyProc.command = [root.themeCtlBin, "random-wallpaper"]
        applyProc.running = false
        applyProc.running = true
    }

    FileView {
        id: colorsFile
        path: root.colorsPath
        preload: true
        watchChanges: true
        printErrors: false
        onLoaded: root.parseColors(text())
        onFileChanged: reload()
    }

    FileView {
        id: activeThemeFile
        path: root.activeThemePath
        preload: true
        watchChanges: true
        printErrors: false
        onLoaded: {
            const val = String(text() || "").trim()
            if (val) {
                root.activeThemeId = val
                root.loadThemes()
            }
        }
        onFileChanged: reload()
    }

    Process {
        id: resolveBinProc
        command: [
            "sh", "-c",
            "for cand in \"$HOME/.local/bin/theme-ctl\" \"$(command -v theme-ctl 2>/dev/null || true)\" \"$1\" \"$HOME/Hyprland-setup/scripts/theme-ctl.sh\"; do " +
            "[ -n \"$cand\" ] && [ -x \"$cand\" ] && { printf '%s\\n' \"$cand\"; exit 0; }; done; exit 1",
            "resolve-theme-ctl",
            root.repoThemeCtl
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = this.text.trim()
                if (resolved) {
                    root.themeCtlBin = resolved
                    root.lastError = ""
                }
            }
        }
        onExited: function(code) {
            if (code === 0 && root.themeCtlBin !== "") {
                root.loadThemes()
                root.loadWallpapers()
            } else {
                root.lastError = "theme-ctl executable not found (run ./install.sh --only-configs)"
            }
        }
    }

    Process {
        id: listThemesProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(this.text)
                    if (parsed.active) root.activeThemeId = parsed.active
                    if (Array.isArray(parsed.themes)) root.themes = parsed.themes
                } catch (e) {}
            }
        }
    }

    Process {
        id: listWallpapersProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(this.text)
                    if (parsed.current !== undefined) root.currentWallpaper = parsed.current
                    if (Array.isArray(parsed.wallpapers)) root.wallpapers = parsed.wallpapers
                } catch (e) {}
            }
        }
    }

    Process {
        id: applyProc
        property string kind: ""
        property string targetId: ""
        property string errOut: ""

        stderr: StdioCollector {
            onStreamFinished: applyProc.errOut = this.text.trim()
        }

        onExited: function(exitCode) {
            root.busy = false
            if (exitCode !== 0) {
                root.lastError = applyProc.errOut || "Theme application failed"
                return
            }
            root.lastError = ""
            colorsFile.reload()
            activeThemeFile.reload()
            root.loadThemes()
            root.loadWallpapers()
            if (applyProc.kind === "theme") {
                root.themeApplied(applyProc.targetId)
            } else {
                root.wallpaperApplied(applyProc.targetId)
            }
        }
    }

    Component.onCompleted: {
        resolveBinProc.running = true
    }
}
