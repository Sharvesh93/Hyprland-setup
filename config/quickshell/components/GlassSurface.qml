import QtQuick

// Minimalist matte-black surface with opaque dark background and subtle dark-grey border.
// No blur, no transparency, no reflections or catchlights.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool elevated: false
    property bool active: false
    property bool topAttached: false
    property bool fullWidth: false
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
    border.color: active ? theme.accentBorder : theme.glassBorder
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.expandEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.expandEasing }
    }

    // Subtle 1px dark-grey outline (top edge omitted when screen-attached; side edges omitted when full-width)
    Rectangle {
        visible: root.topAttached
        anchors.fill: parent
        anchors.topMargin: -1
        anchors.leftMargin: root.fullWidth ? -1 : 0
        anchors.rightMargin: root.fullWidth ? -1 : 0
        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: root.bottomCornerRadius
        bottomRightRadius: root.bottomCornerRadius
        color: "transparent"
        border.width: 1
        border.color: root.active ? root.theme.accentBorder : root.theme.glassBorder
    }
}
