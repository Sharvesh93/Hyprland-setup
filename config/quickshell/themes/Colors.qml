pragma Singleton
import QtQuick

QtObject {
    id: colors

    // Dominant and complementary colors dynamically generated from wallpaper
    readonly property color background: "#111318"
    readonly property color surface: "#111318"
    readonly property color surfaceContainer: "#1e1f25"
    readonly property color surfaceContainerLow: "#1a1b20"
    readonly property color surfaceContainerHigh: "#282a2f"
    readonly property color surfaceContainerHighest: "#33353a"

    readonly property color primary: "#adc6ff"
    readonly property color primaryContainer: "#2b4678"
    readonly property color textOnPrimary: "#102f60"
    readonly property color textOnPrimaryContainer: "#d8e2ff"

    readonly property color secondary: "#bfc6dc"
    readonly property color secondaryContainer: "#3f4759"
    readonly property color textOnSecondary: "#293041"

    readonly property color tertiary: "#debcdf"
    readonly property color tertiaryContainer: "#583e5b"
    readonly property color textOnTertiary: "#402843"

    readonly property color textColor: "#e2e2e9"
    readonly property color textSecondary: "#c4c6d0"
    readonly property color textTertiary: "#8e9099"

    readonly property color outline: "#8e9099"
    readonly property color outlineVariant: "#44474f"

    readonly property color error: "#ffb4ab"
    readonly property color errorContainer: "#93000a"

    // Glass & transparency tuning for minimalist rice
    readonly property color barBg: Qt.rgba(surface.r, surface.g, surface.b, 0.68)
    readonly property color cardBg: Qt.rgba(surfaceContainer.r, surfaceContainer.g, surfaceContainer.b, 0.75)
    readonly property color cardBgHover: Qt.rgba(surfaceContainerHigh.r, surfaceContainerHigh.g, surfaceContainerHigh.b, 0.85)
    readonly property color activePillBg: Qt.rgba(primary.r, primary.g, primary.b, 0.22)
    readonly property color activePillFg: primary
    readonly property color inactivePillBg: Qt.rgba(surfaceContainerHighest.r, surfaceContainerHighest.g, surfaceContainerHighest.b, 0.35)
    readonly property color modalBackdrop: Qt.rgba(0.02, 0.02, 0.03, 0.55)
}
