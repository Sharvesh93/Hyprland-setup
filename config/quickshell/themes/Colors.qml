pragma Singleton
import QtQuick

QtObject {
    id: colors

    // Dominant and complementary colors dynamically generated from wallpaper
    readonly property color background: "#141318"
    readonly property color surface: "#141318"
    readonly property color surfaceContainer: "#201f24"
    readonly property color surfaceContainerLow: "#1c1b20"
    readonly property color surfaceContainerHigh: "#2b292f"
    readonly property color surfaceContainerHighest: "#36343a"

    readonly property color primary: "#ccbeff"
    readonly property color primaryContainer: "#4a3e76"
    readonly property color textOnPrimary: "#33275e"
    readonly property color textOnPrimaryContainer: "#e7deff"

    readonly property color secondary: "#cac3dc"
    readonly property color secondaryContainer: "#494458"
    readonly property color textOnSecondary: "#322e41"

    readonly property color tertiary: "#eeb8ca"
    readonly property color tertiaryContainer: "#623b4a"
    readonly property color textOnTertiary: "#492534"

    readonly property color textColor: "#e6e1e9"
    readonly property color textSecondary: "#cac4cf"
    readonly property color textTertiary: "#938f99"

    readonly property color outline: "#938f99"
    readonly property color outlineVariant: "#48454e"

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
