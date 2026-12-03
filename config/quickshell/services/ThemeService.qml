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

    // Base neutral Graphite palette tokens (Graphite fallback until colors.json loads).
    // QuickShell shell chrome remains neutral charcoal/graphite/frosted-white/silver
    // with restrained cool blue accents, preventing reddish/pink Matugen drift.
    property color background: "#0c0e13"
    property color surface: "#13161d"
    property color surfaceLow: "#171b23"
    property color surfaceContainer: "#1c202a"
    property color surfaceHigh: "#252a36"
    property color surfaceHighest: "#313746"
    property color primary: "#6b9eff"
    property color primaryContainer: "#263a61"
    property color textOnPrimary: "#091120"
    property color secondary: "#a9b2c2"
    property color tertiary: "#7fb6d4"
    property color textPrimary: "#f2f5f9"
    property color textSecondary: "#aeb6c4"
    property color outline: "#707888"
    property color outlineVariant: "#3b4252"
    property color error: "#d66c73"

    // Liquid-glass optical tokens (clear obsidian/silver glass, paired with ignore_alpha = 0.14).
    // Avoids milky white wash in centers while concentrating reflections on curved edges & rims.
    readonly property color glassBg: Qt.rgba(0.06, 0.07, 0.10, 0.24)
    readonly property color glassElevated: Qt.rgba(0.06, 0.07, 0.10, 0.34)
    readonly property color glassDepthTint: Qt.rgba(0.03, 0.04, 0.06, 0.16)
    readonly property color glassTile: Qt.rgba(1, 1, 1, 0.055)
    readonly property color glassTileHover: Qt.rgba(1, 1, 1, 0.105)
    readonly property color glassTilePressed: Qt.rgba(1, 1, 1, 0.14)
    readonly property color glassBorder: Qt.rgba(1, 1, 1, 0.22)
    readonly property color glassRimBright: Qt.rgba(1, 1, 1, 0.54)
    readonly property color glassRimSoft: Qt.rgba(1, 1, 1, 0.12)
    readonly property color glassHighlight: Qt.rgba(1, 1, 1, 0.11)
    readonly property color glassShadow: Qt.rgba(0, 0, 0, 0.34)
    readonly property color accentSoft: Qt.rgba(primary.r, primary.g, primary.b, 0.18)
    readonly property color accentBorder: Qt.rgba(primary.r, primary.g, primary.b, 0.48)
    readonly property color success: "#59c793"
    readonly property color batteryFull: "#7bd9b0"
    readonly property color warning: "#e5b567"
    readonly property color critical: "#ef6b73"

    property string activeThemeId: "graphite"
    property string currentWallpaper: ""
    property var themes: []
    property var wallpapers: []
    property bool busy: false
    property string lastError: ""

    signal wallpaperApplied(string path)
    signal themeApplied(string themeId)

    // Keep QuickShell UI chrome strictly neutral/cool even when Matugen extracts warm/red hues.
    function clampCoolOrNeutral(colorStr, fallbackHex) {
        if (!colorStr) return fallbackHex
        const c = Qt.color(colorStr)
        if (!c || isNaN(c.r)) return fallbackHex
        // Reject noticeable red/orange/pink chroma bias while keeping cool blues & neutral silvers
        if (c.r > c.b + 0.08 && c.r > c.g + 0.04) {
            return fallbackHex
        }
        return colorStr
    }

    function parseColors(raw) {
        const text = String(raw || "").trim()
        if (!text) return
        try {
            const c = JSON.parse(text)
            if (c.primary) root.primary = clampCoolOrNeutral(c.primary, "#6b9eff")
            if (c.secondary) root.secondary = clampCoolOrNeutral(c.secondary, "#a9b2c2")
            if (c.tertiary) root.tertiary = clampCoolOrNeutral(c.tertiary, "#7fb6d4")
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
