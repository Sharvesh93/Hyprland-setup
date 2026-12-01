import QtQuick
import QtQuick.Layouts

// Mac-inspired liquid-glass Control Center tile with circular icon badge,
// neutral silver hover illumination, restrained cool-blue active state, and balanced typography.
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
            : (active ? Qt.rgba(1, 1, 1, 0.085) : theme.glassTile))
    border.width: 1
    border.color: hovered
        ? Qt.rgba(1, 1, 1, 0.28)
        : (active ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.13))
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }

    // Subtle top edge glass specular reflection
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 1
        height: 16
        radius: Math.max(4, root.radius - 1)
        opacity: root.hovered ? 0.75 : (root.active ? 0.55 : 0.35)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
            GradientStop { position: 1.0; color: "transparent" }
        }

        Behavior on opacity {
            NumberAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
        }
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

        // Circular Control Center icon badge (restrained cool blue when active, neutral glass when off)
        Rectangle {
            Layout.preferredWidth: 32
            Layout.preferredHeight: 32
            Layout.alignment: Qt.AlignVCenter
            radius: 16
            color: root.active ? root.theme.primary : Qt.rgba(1, 1, 1, 0.09)
            border.width: 1
            border.color: root.active ? Qt.rgba(1, 1, 1, 0.25) : Qt.rgba(1, 1, 1, 0.12)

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
                color: root.active ? root.theme.textSecondary : Qt.rgba(root.theme.textSecondary.r, root.theme.textSecondary.g, root.theme.textSecondary.b, 0.80)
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
