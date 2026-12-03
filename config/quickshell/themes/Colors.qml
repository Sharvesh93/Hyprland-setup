pragma Singleton
import QtQuick

QtObject {
    id: colors

    // Dominant and complementary colors dynamically generated from wallpaper
    readonly property color background: "#1a1111"
    readonly property color surface: "#1a1111"
    readonly property color surfaceContainer: "#271d1d"
    readonly property color surfaceContainerLow: "#221919"
    readonly property color surfaceContainerHigh: "#322827"
    readonly property color surfaceContainerHighest: "#3d3232"

    readonly property color primary: "#ffb3b4"
    readonly property color primaryContainer: "#733336"
    readonly property color textOnPrimary: "#561d21"
    readonly property color textOnPrimaryContainer: "#ffdad9"

    readonly property color secondary: "#e6bdbc"
    readonly property color secondaryContainer: "#5d3f3f"
    readonly property color textOnSecondary: "#44292a"

    readonly property color tertiary: "#e5c18d"
    readonly property color tertiaryContainer: "#5b421a"
    readonly property color textOnTertiary: "#422c05"

    readonly property color textColor: "#f0dede"
    readonly property color textSecondary: "#d7c1c1"
    readonly property color textTertiary: "#a08c8c"

    readonly property color outline: "#a08c8c"
    readonly property color outlineVariant: "#524343"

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
