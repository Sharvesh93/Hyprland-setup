import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Layered Liquid Glass optical material (localized to this surface; compositor blur comes
// from Hyprland's minimal-island hl.layer_rule with ignore_alpha = 0.14):
//   1. Clear obsidian-graphite translucent glass + thin illuminated outer edge
//   2. Optically clear center + subtle cool silver top transmission & depth anchor
//   3. Tight corner/shoulder curved specular & neutral silver bounce via Shapes + MultiEffect
//   4. Crisp curved top-edge meniscus highlight & bottom edge sheen
//   5. Inset Fresnel inner reflection rim
//   6. Tapered top specular catchlight & subtle bottom-edge glint
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool elevated: false
    property bool active: false
    property bool topAttached: false
    property real cornerRadius: motion.islandRadius

    readonly property real topCornerRadius: topAttached ? 0 : cornerRadius
    readonly property real bottomCornerRadius: cornerRadius

    topLeftRadius: topCornerRadius
    topRightRadius: topCornerRadius
    bottomLeftRadius: bottomCornerRadius
    bottomRightRadius: bottomCornerRadius
    color: active
        ? theme.accentSoft
        : (elevated ? theme.glassElevated : theme.glassBg)
    border.width: topAttached ? 0 : 1
    border.color: active
        ? theme.accentBorder
        : (elevated ? Qt.rgba(1, 1, 1, 0.21) : Qt.rgba(1, 1, 1, 0.26))
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.expandEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.expandEasing }
    }

    // Layer 1: Optically clear center with subtle upper silver refraction & grounded depth
    // Keeps interior alpha >= 0.20 (above ignore_alpha = 0.14) without cloudy haze.
    Rectangle {
        anchors.fill: parent
        topLeftRadius: root.topCornerRadius
        topRightRadius: root.topCornerRadius
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: root.bottomCornerRadius
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Qt.rgba(0.92, 0.95, 1.0, root.elevated ? 0.045 : 0.06) }
            GradientStop { position: 0.26; color: "transparent" }
            GradientStop { position: 0.72; color: "transparent" }
            GradientStop { position: 1.0; color: root.theme.glassDepthTint }
        }
    }

    // Layer 2: Localized curved shoulder highlights & soft silver bounce (rounded-masked)
    Rectangle {
        id: glassMask
        anchors.fill: parent
        topLeftRadius: root.topCornerRadius
        topRightRadius: root.topCornerRadius
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: root.bottomCornerRadius
        color: "#ffffff"
        visible: false
        layer.enabled: true
    }

    Item {
        id: opticalCausticsSource
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Shape {
            anchors.fill: parent
            antialiasing: true

            // Upper-left convex lens specular shoulder (cool frosted white)
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: opticalCausticsSource.width * 0.14
                    centerY: opticalCausticsSource.height * 0.06
                    centerRadius: Math.max(opticalCausticsSource.width * 0.26, 62)
                    focalX: centerX
                    focalY: centerY
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.elevated ? 0.14 : 0.20) }
                    GradientStop { position: 0.45; color: Qt.rgba(0.86, 0.91, 1.0, 0.04) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
                PathRectangle {
                    x: 0; y: 0
                    width: opticalCausticsSource.width
                    height: opticalCausticsSource.height
                }
            }

            // Upper-right delicate reflection
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: opticalCausticsSource.width * 0.88
                    centerY: opticalCausticsSource.height * 0.06
                    centerRadius: Math.max(opticalCausticsSource.width * 0.20, 52)
                    focalX: centerX
                    focalY: centerY
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.elevated ? 0.08 : 0.13) }
                    GradientStop { position: 0.65; color: "transparent" }
                }
                PathRectangle {
                    x: 0; y: 0
                    width: opticalCausticsSource.width
                    height: opticalCausticsSource.height
                }
            }

            // Bottom-right subtle cool-silver internal reflection
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: opticalCausticsSource.width * 0.84
                    centerY: opticalCausticsSource.height * 0.98
                    centerRadius: Math.max(opticalCausticsSource.width * 0.24, 58)
                    focalX: centerX
                    focalY: centerY
                    GradientStop { position: 0.0; color: Qt.rgba(0.84, 0.89, 0.97, 0.09) }
                    GradientStop { position: 0.60; color: "transparent" }
                }
                PathRectangle {
                    x: 0; y: 0
                    width: opticalCausticsSource.width
                    height: opticalCausticsSource.height
                }
            }
        }
    }

    MultiEffect {
        anchors.fill: parent
        source: opticalCausticsSource
        blurEnabled: true
        blur: 0.30
        blurMax: 12
        autoPaddingEnabled: false
        maskEnabled: true
        maskSource: glassMask
        opacity: root.elevated ? 0.85 : 1.0
    }

    // Layer 3: Focused curved meniscus highlight & subtle bottom edge bounce
    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 1
        anchors.rightMargin: 1
        anchors.bottomMargin: 1
        anchors.topMargin: root.topAttached ? 0 : 1
        topLeftRadius: Math.max(0, root.topCornerRadius - 1)
        topRightRadius: Math.max(0, root.topCornerRadius - 1)
        bottomLeftRadius: Math.max(2, root.bottomCornerRadius - 1)
        bottomRightRadius: Math.max(2, root.bottomCornerRadius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, root.topAttached ? (root.elevated ? 0.08 : 0.11) : (root.elevated ? 0.16 : 0.22)) }
            GradientStop { position: 0.10; color: Qt.rgba(1, 1, 1, root.elevated ? 0.03 : 0.05) }
            GradientStop { position: 0.26; color: "transparent" }
            GradientStop { position: 0.88; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, root.elevated ? 0.08 : 0.12) }
        }
    }

    // Layer 4: Outer & inner illuminated Fresnel glass rim (top edge omitted when screen-attached)
    Rectangle {
        visible: root.topAttached
        anchors.fill: parent
        anchors.topMargin: -1
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: root.bottomCornerRadius
        color: "transparent"
        border.width: 1
        border.color: root.active
            ? root.theme.accentBorder
            : (root.elevated ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.26))
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 1
        anchors.rightMargin: 1
        anchors.bottomMargin: 1
        anchors.topMargin: root.topAttached ? -1 : 1
        topLeftRadius: Math.max(0, root.topCornerRadius - 1)
        topRightRadius: Math.max(0, root.topCornerRadius - 1)
        bottomLeftRadius: Math.max(2, root.bottomCornerRadius - 1)
        bottomRightRadius: Math.max(2, root.bottomCornerRadius - 1)
        color: "transparent"
        border.width: 1
        border.color: root.active ? Qt.rgba(1, 1, 1, 0.32) : root.theme.glassRimSoft
    }

    // Layer 5: Crisp tapered top specular catchlight (floating mode only; screen-attached uses soft sheen)
    Rectangle {
        visible: !root.topAttached
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.topMargin: 1
        width: Math.max(0, parent.width - root.bottomCornerRadius * 1.1)
        height: 1
        opacity: root.elevated ? 0.70 : 0.90
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.16; color: root.theme.glassRimBright }
            GradientStop { position: 0.84; color: root.theme.glassRimBright }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // Layer 6: Tapered bottom-edge glass reflection along the curved lower lip
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottomMargin: 1
        width: Math.max(0, parent.width - root.bottomCornerRadius * 1.35)
        height: 1
        opacity: root.elevated ? 0.44 : 0.62
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.20; color: root.theme.glassRimBright }
            GradientStop { position: 0.80; color: root.theme.glassRimBright }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
