pragma Singleton
import QtQuick

QtObject {
    id: colors

    readonly property color background: "#0c0b0c"
    readonly property color surface: "#121012"
    readonly property color surfaceContainer: "#1b181b"
    readonly property color surfaceContainerLow: "#161416"
    readonly property color surfaceContainerHigh: "#252125"
    readonly property color surfaceContainerHighest: "#312c31"

    readonly property color primary: "#b59790"
    readonly property color primaryContainer: "#473734"
    readonly property color textOnPrimary: "#140f0e"
    readonly property color textOnPrimaryContainer: "#f3ddd8"

    readonly property color secondary: "#a5a0b6"
    readonly property color secondaryContainer: "#3a3748"
    readonly property color textOnSecondary: "#16141d"

    readonly property color tertiary: "#87a9b0"
    readonly property color tertiaryContainer: "#2b3e42"
    readonly property color textOnTertiary: "#0f1719"

    readonly property color textColor: "#f3f1f0"
    readonly property color textSecondary: "#c2bcb9"
    readonly property color textTertiary: "#7f7674"

    readonly property color outline: "#7f7674"
    readonly property color outlineVariant: "#453e3d"

    readonly property color error: "#c38b7b"
    readonly property color errorContainer: "#4f2721"

    readonly property color barBg: Qt.rgba(surface.r, surface.g, surface.b, 0.72)
    readonly property color cardBg: Qt.rgba(surfaceContainer.r, surfaceContainer.g, surfaceContainer.b, 0.78)
    readonly property color cardBgHover: Qt.rgba(surfaceContainerHigh.r, surfaceContainerHigh.g, surfaceContainerHigh.b, 0.88)
    readonly property color activePillBg: Qt.rgba(primary.r, primary.g, primary.b, 0.22)
    readonly property color activePillFg: primary
    readonly property color inactivePillBg: Qt.rgba(surfaceContainerHighest.r, surfaceContainerHighest.g, surfaceContainerHighest.b, 0.35)
    readonly property color modalBackdrop: Qt.rgba(0.02, 0.02, 0.03, 0.55)
}
