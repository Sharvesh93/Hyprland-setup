pragma Singleton
import QtQuick

QtObject {
    id: colors

    // Dominant and complementary colors dynamically generated from wallpaper
    readonly property color background: "#0c0e13"
    readonly property color surface: "#13161d"
    readonly property color surfaceContainer: "#1c202a"
    readonly property color surfaceContainerLow: "#171b23"
    readonly property color surfaceContainerHigh: "#252a36"
    readonly property color surfaceContainerHighest: "#313746"

    readonly property color primary: "#6b9eff"
    readonly property color primaryContainer: "#263a61"
    readonly property color textOnPrimary: "#091120"
    readonly property color textOnPrimaryContainer: "#dce8ff"

    readonly property color secondary: "#a9b2c2"
    readonly property color secondaryContainer: "#2e3442"
    readonly property color textOnSecondary: "#101319"

    readonly property color tertiary: "#7fb6d4"
    readonly property color tertiaryContainer: "#253b4a"
    readonly property color textOnTertiary: "#0b141a"

    readonly property color textColor: "#f1f4f8"
    readonly property color textSecondary: "#a9b2c2"
    readonly property color textTertiary: "#707888"

    readonly property color outline: "#707888"
    readonly property color outlineVariant: "#3b4252"

    readonly property color error: "#e07a7a"
    readonly property color errorContainer: "#4d2326"

    // Glass & transparency tuning for minimalist rice
    readonly property color barBg: Qt.rgba(surface.r, surface.g, surface.b, 0.68)
    readonly property color cardBg: Qt.rgba(surfaceContainer.r, surfaceContainer.g, surfaceContainer.b, 0.75)
    readonly property color cardBgHover: Qt.rgba(surfaceContainerHigh.r, surfaceContainerHigh.g, surfaceContainerHigh.b, 0.85)
    readonly property color activePillBg: Qt.rgba(primary.r, primary.g, primary.b, 0.22)
    readonly property color activePillFg: primary
    readonly property color inactivePillBg: Qt.rgba(surfaceContainerHighest.r, surfaceContainerHighest.g, surfaceContainerHighest.b, 0.35)
    readonly property color modalBackdrop: Qt.rgba(0.02, 0.02, 0.03, 0.55)
}
