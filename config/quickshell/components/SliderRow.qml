import QtQuick
import QtQuick.Layouts

// Minimal liquid-glass slider control for output volume, mic volume, and brightness.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property string icon: ""
    property string label: ""
    property int value: 50
    property int minValue: 0
    property int maxValue: 100
    property bool muted: false

    signal valueEdited(int nextValue)
    signal iconClicked()

    implicitHeight: 42
    radius: motion.cardRadius
    color: theme.glassTile
    border.width: 1
    border.color: theme.glassBorder
    clip: true

    // Subtle glass top edge reflection
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 1
        height: 16
        radius: Math.max(4, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.12) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 12
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: 14
            color: root.muted
                ? Qt.rgba(root.theme.error.r, root.theme.error.g, root.theme.error.b, 0.24)
                : (iconMouse.containsMouse ? Qt.rgba(root.theme.primary.r, root.theme.primary.g, root.theme.primary.b, 0.34) : root.theme.accentSoft)
            border.width: 1
            border.color: root.muted
                ? Qt.rgba(root.theme.error.r, root.theme.error.g, root.theme.error.b, 0.45)
                : (iconMouse.containsMouse ? root.theme.accentBorder : root.theme.glassBorder)

            Behavior on color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.muted ? root.theme.error : root.theme.primary
                font.family: root.motion.fontFamily
                font.pixelSize: 14
                verticalAlignment: Text.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
            }

            MouseArea {
                id: iconMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.iconClicked()
            }
        }

        Item {
            id: trackWrap
            Layout.fillWidth: true
            Layout.preferredHeight: 24

            readonly property real ratio: Math.max(0, Math.min(1, (root.value - root.minValue) / Math.max(1, root.maxValue - root.minValue)))

            Rectangle {
                id: track
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 6
                radius: 3
                color: Qt.rgba(1, 1, 1, 0.14)

                Rectangle {
                    width: Math.max(6, parent.width * trackWrap.ratio)
                    height: parent.height
                    radius: 3
                    color: root.muted ? root.theme.outline : root.theme.primary

                    Behavior on width {
                        enabled: !dragArea.pressed
                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                    }
                }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor

                function updateFromX(mx) {
                    const r = Math.max(0, Math.min(1, mx / Math.max(1, width)))
                    const nextVal = Math.round(root.minValue + r * (root.maxValue - root.minValue))
                    root.valueEdited(nextVal)
                }

                onPressed: function(mouse) { updateFromX(mouse.x) }
                onPositionChanged: function(mouse) { if (pressed) updateFromX(mouse.x) }
            }
        }

        Text {
            Layout.preferredWidth: 38
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignVCenter
            text: root.muted ? "mute" : (root.value + "%")
            color: root.theme.textSecondary
            font.family: root.motion.fontFamily
            font.pixelSize: 11
        }
    }
}
