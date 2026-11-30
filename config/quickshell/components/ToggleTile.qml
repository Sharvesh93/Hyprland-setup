import QtQuick
import QtQuick.Layouts

// Compact liquid-glass toggle tile used in Quick Settings.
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

    implicitHeight: 50
    radius: motion.cardRadius
    color: active
        ? theme.accentSoft
        : (hovered ? theme.glassTileHover : theme.glassTile)
    border.width: 1
    border.color: active ? theme.accentBorder : theme.glassBorder
    scale: mouseArea.pressed ? 0.97 : 1.0

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on scale {
        NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 8

        Text {
            text: root.icon
            color: root.active ? root.theme.primary : root.theme.textSecondary
            font.family: root.motion.fontFamily
            font.pixelSize: 15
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
