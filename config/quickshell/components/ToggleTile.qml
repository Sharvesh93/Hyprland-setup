import QtQuick
import QtQuick.Layouts

// Flat matte-black Control Center tile with circular icon badge and subtle dark-grey borders.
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

    implicitHeight: 54
    radius: motion.cardRadius
    color: pressed
        ? theme.glassTilePressed
        : (hovered
            ? theme.glassTileHover
            : (active ? theme.glassHighlight : theme.glassTile))
    border.width: 1
    border.color: hovered
        ? theme.glassRimBright
        : (active ? theme.glassBorder : theme.glassRimSoft)
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 11
        anchors.topMargin: root.hovered && !root.pressed ? -0.5 : 0
        spacing: 10

        Behavior on anchors.topMargin {
            NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
        }

        // Circular Control Center icon badge
        Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            Layout.alignment: Qt.AlignVCenter
            radius: 16
            color: root.active ? root.theme.primary : "#1e212a"
            border.width: 1
            border.color: root.active ? root.theme.accentBorder : root.theme.glassBorder

            Behavior on color {
                ColorAnimation { duration: root.motion.colorDuration; easing.type: root.motion.hoverEasing }
            }

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.active ? "#ffffff" : root.theme.textSecondary
                font.family: root.motion.iconFamily
                font.pixelSize: 15
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 1

            Text {
                text: root.label
                color: root.theme.textPrimary
                font.family: root.motion.fontFamily
                font.pixelSize: 12
                font.weight: Font.Medium
                font.letterSpacing: -0.1
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                visible: root.subtitle !== ""
                text: root.subtitle
                color: root.active ? root.theme.textSecondary : "#7f848f"
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                font.weight: Font.Normal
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
