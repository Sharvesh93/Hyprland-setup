import QtQuick
import QtQuick.Layouts

// Compact liquid-glass toggle tile with restrained accent glow and subtle hover lift.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property string icon: ""
    property string label: ""
    property string subtitle: ""
    property bool active: false

    signal clicked()

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool pressed: mouseArea.pressed

    implicitHeight: 52
    radius: motion.cardRadius
    color: active
        ? theme.accentSoft
        : (pressed
            ? Qt.rgba(theme.surfaceHighest.r, theme.surfaceHighest.g, theme.surfaceHighest.b, 0.50)
            : (hovered ? theme.glassTileHover : theme.glassTile))
    border.width: 1
    border.color: active
        ? theme.accentBorder
        : (hovered ? Qt.rgba(theme.primary.r, theme.primary.g, theme.primary.b, 0.42) : theme.glassBorder)
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }

    // Top specular glass catchlight (brightens gently on hover/active)
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 1
        height: 18
        radius: Math.max(4, root.radius - 1)
        opacity: root.active ? 0.95 : (root.hovered ? 0.80 : 0.45)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
            GradientStop { position: 0.5; color: Qt.rgba(root.theme.primary.r, root.theme.primary.g, root.theme.primary.b, 0.06) }
            GradientStop { position: 1.0; color: "transparent" }
        }

        Behavior on opacity {
            NumberAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 11
        anchors.rightMargin: 11
        anchors.topMargin: root.hovered && !root.pressed ? -1 : 0
        spacing: 9

        Behavior on anchors.topMargin {
            NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
        }

        Text {
            text: root.icon
            color: root.active
                ? root.theme.primary
                : (root.hovered ? root.theme.textPrimary : root.theme.textSecondary)
            font.family: root.motion.fontFamily
            font.pixelSize: 15
            verticalAlignment: Text.AlignVCenter
            Layout.alignment: Qt.AlignVCenter
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            Text {
                text: root.label
                color: root.theme.textPrimary
                font.family: root.motion.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                color: root.active ? root.theme.primary : root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
