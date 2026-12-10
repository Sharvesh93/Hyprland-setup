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
    readonly property string activeWallpaperPath: stateHome + "/minimal-arch/active-wallpaper"
    readonly property string repoThemeCtl: Qt.resolvedUrl("../../../scripts/theme-ctl.sh").toString().replace(/^file:\/\//, "")

    property string themeCtlBin: ""
    property string _lastWallpapersRaw: ""
    property bool _pendingWallpapersReload: false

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

    // Matte-black surface & border tokens (opaque dark surfaces, subtle dark-grey borders, no blur/translucency).
    readonly property color glassBg: "#0b0c0f"
    readonly property color glassElevated: "#0e0f13"
    readonly property color glassDepthTint: "#121419"
    readonly property color glassTile: "#15171d"
    readonly property color glassTileHover: "#1c1f27"
    readonly property color glassTilePressed: "#232731"
    readonly property color glassBorder: "#242730"
    readonly property color glassRimBright: "#2e323d"
    readonly property color glassRimSoft: "#1a1c23"
    readonly property color glassHighlight: "#181a21"
    readonly property color glassShadow: "#07080a"
    readonly property color accentSoft: "#171c26"
    readonly property color accentBorder: "#3a4963"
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
        activeWallpaperFile.reload()
        loadThemes()
    }

    function loadThemes() {
        if (!ensureCtl()) return
        listThemesProc.command = [root.themeCtlBin, "list", "--json"]
        listThemesProc.running = false
        listThemesProc.running = true
    }

    function loadWallpapers(force) {
        if (!ensureCtl()) return
        if (listWallpapersProc.running) {
            if (force) root._pendingWallpapersReload = true
            return
        }
        listWallpapersProc.command = [root.themeCtlBin, "wallpapers-json"]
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

    FileView {
        id: activeWallpaperFile
        path: root.activeWallpaperPath
        preload: true
        watchChanges: true
        printErrors: false
        onLoaded: {
            const val = String(text() || "").trim()
            if (val && val !== root.currentWallpaper) {
                root.currentWallpaper = val
                root.loadWallpapers(true)
            }
        }
        onFileChanged: reload()
    }

    Timer {
        id: thumbRefreshTimer
        interval: 350
        repeat: false
        onTriggered: root.loadWallpapers(true)
    }

    Process {
        id: resolveBinProc
        command: [
            "sh", "-c",
            "for cand in \"$HOME/.local/bin/theme-ctl\" \"$(command -v theme-ctl 2>/dev/null || true)\" \"$1\" \"$HOME/Hyprland-Setup/scripts/theme-ctl.sh\"; do " +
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
                const raw = String(this.text || "").trim()
                if (!raw) return
                try {
                    const parsed = JSON.parse(raw)
                    if (raw !== root._lastWallpapersRaw) {
                        root._lastWallpapersRaw = raw
                        if (parsed.current !== undefined) root.currentWallpaper = parsed.current
                        if (Array.isArray(parsed.wallpapers)) root.wallpapers = parsed.wallpapers
                    }
                    if (parsed.thumbs_pending === true && !thumbRefreshTimer.running) {
                        thumbRefreshTimer.start()
                    }
                } catch (e) {}
            }
        }
        onExited: {
            if (root._pendingWallpapersReload) {
                root._pendingWallpapersReload = false
                root.loadWallpapers(false)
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
            activeWallpaperFile.reload()
            root.loadThemes()
            root.loadWallpapers(true)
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
