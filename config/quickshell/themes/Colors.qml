pragma Singleton
import QtQuick

QtObject {
    id: colors

    // Dominant and complementary colors dynamically generated from wallpaper
    readonly property color background: "#181115"
    readonly property color surface: "#181115"
    readonly property color surfaceContainer: "#251d21"
    readonly property color surfaceContainerLow: "#21191d"
    readonly property color surfaceContainerHigh: "#30282b"
    readonly property color surfaceContainerHighest: "#3b3236"

    readonly property color primary: "#fcb0d5"
    readonly property color primaryContainer: "#6c3353"
    readonly property color textOnPrimary: "#521d3c"
    readonly property color textOnPrimaryContainer: "#ffd8e8"

    readonly property color secondary: "#e0bdcc"
    readonly property color secondaryContainer: "#58404b"
    readonly property color textOnSecondary: "#402a35"

    readonly property color tertiary: "#f3bb9a"
    readonly property color tertiaryContainer: "#643d25"
    readonly property color textOnTertiary: "#4a2811"

    readonly property color textColor: "#eedfe3"
    readonly property color textSecondary: "#d4c2c8"
    readonly property color textTertiary: "#9c8d92"

    readonly property color outline: "#9c8d92"
    readonly property color outlineVariant: "#504349"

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
