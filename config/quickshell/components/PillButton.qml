import QtQuick
import QtQuick.Layouts

// Interactive compact pill button used inside the collapsed bar and panel headers.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property string icon: ""
    property string label: ""
    property color accentColor: theme.primary
    property bool active: false
    property int horizontalPadding: 9
    property int verticalPadding: 4
    property int iconSize: 14
    property int labelSize: 12

    signal clicked()

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool pressed: mouseArea.pressed

    implicitWidth: contentRow.implicitWidth + horizontalPadding * 2
    implicitHeight: Math.max(26, contentRow.implicitHeight + verticalPadding * 2)
    radius: height / 2
    color: active
        ? theme.accentSoft
        : (hovered ? theme.glassHighlight : "transparent")
    border.width: 1
    border.color: active
        ? theme.accentBorder
        : (hovered ? theme.glassBorder : "transparent")
    scale: pressed ? 0.96 : 1.0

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
        id: contentRow
        anchors.centerIn: parent
        spacing: 5

        Text {
            visible: root.icon !== ""
            text: root.icon
            color: root.active ? root.theme.primary : root.accentColor
            font.family: root.motion.fontFamily
            font.pixelSize: root.iconSize
            Layout.alignment: Qt.AlignVCenter
        }

        Text {
            visible: root.label !== ""
            text: root.label
            color: root.active ? root.theme.textPrimary : root.theme.textPrimary
            font.family: root.motion.fontFamily
            font.pixelSize: root.labelSize
            font.weight: root.active ? Font.DemiBold : Font.Normal
            Layout.alignment: Qt.AlignVCenter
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
