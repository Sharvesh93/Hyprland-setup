import QtQuick

// Liquid-glass container with translucent tint, subtle top specular highlight,
// and a restrained hairline outline.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool elevated: false
    property bool active: false
    property real cornerRadius: motion.islandRadius

    radius: cornerRadius
    color: active
        ? theme.accentSoft
        : (elevated ? theme.glassElevated : theme.glassBg)
    border.width: 1
    border.color: active ? theme.accentBorder : theme.glassBorder
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.expandEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.expandEasing }
    }

    // Subtle liquid-glass top specular sheen.
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.07) }
            GradientStop { position: 0.28; color: Qt.rgba(1, 1, 1, 0.015) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
