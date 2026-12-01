import QtQuick

// Multi-layered Liquid Glass surface:
// - Translucent surface tint allowing Hyprland compositor blur & wallpaper hue transmission
// - Subtle diagonal accent & depth refraction gradient
// - Fine top & bottom lens specular highlights
// - Soft illuminated inner & outer hairline rims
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

    // Layer 1: Subtle tonal transmission & vertical depth gradient
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Qt.rgba(root.theme.primary.r, root.theme.primary.g, root.theme.primary.b, 0.09) }
            GradientStop { position: 0.30; color: Qt.rgba(root.theme.secondary.r, root.theme.secondary.g, root.theme.secondary.b, 0.03) }
            GradientStop { position: 0.72; color: "transparent" }
            GradientStop { position: 1.0; color: root.theme.glassDepthTint }
        }
    }

    // Layer 2: Soft top specular glass lens highlight
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 1
        anchors.leftMargin: 2
        anchors.rightMargin: 2
        height: Math.min(26, Math.max(10, Math.round(parent.height * 0.40)))
        radius: Math.max(4, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.elevated ? 0.19 : 0.22) }
            GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.05) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Layer 3: Soft bottom internal light bounce
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottomMargin: 1
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        height: Math.min(10, Math.max(5, Math.round(parent.height * 0.14)))
        radius: Math.max(3, root.radius - 2)
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.07) }
        }
    }

    // Layer 4: Inner illuminated rim edge
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.max(2, root.radius - 1)
        color: "transparent"
        border.width: 1
        border.color: root.active ? Qt.rgba(1, 1, 1, 0.26) : root.theme.glassRimSoft
    }

    // Layer 5: Crisp top-edge specular glint line
    Rectangle {
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 1
        width: Math.max(0, parent.width - root.radius * 1.25)
        height: 1
        color: root.theme.glassRimBright
        opacity: root.elevated ? 0.72 : 0.90
    }
}
