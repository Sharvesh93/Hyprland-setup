import QtQuick
import QtQuick.Layouts

// Mac-inspired liquid-glass slider control with frosted-white track fill,
// neutral silver icon well, soft hover illumination, and tabular mono telemetry.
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

    readonly property bool hovered: dragArea.containsMouse || iconMouse.containsMouse

    implicitHeight: 42
    radius: motion.cardRadius
    color: hovered ? theme.glassTileHover : theme.glassTile
    border.width: 1
    border.color: hovered ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(1, 1, 1, 0.13)
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }

    // Subtle glass top edge reflection
    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 1
        height: 14
        radius: Math.max(4, root.radius - 1)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.09) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 9
        anchors.rightMargin: 12
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: 14
            color: iconMouse.pressed
                ? Qt.rgba(1, 1, 1, 0.18)
                : (iconMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(1, 1, 1, 0.08))
            border.width: 1
            border.color: iconMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.12)

            Behavior on color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.muted ? root.theme.outline : root.theme.textPrimary
                font.family: root.motion.iconFamily
                font.pixelSize: 13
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
                height: 7
                radius: 3.5
                color: Qt.rgba(1, 1, 1, 0.12)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.08)

                Rectangle {
                    width: Math.max(8, parent.width * trackWrap.ratio)
                    height: parent.height
                    radius: 3.5
                    color: root.muted
                        ? Qt.rgba(1, 1, 1, 0.28)
                        : (dragArea.containsMouse || dragArea.pressed
                            ? "#ffffff"
                            : Qt.rgba(0.92, 0.95, 1.0, 0.88))

                    Behavior on width {
                        enabled: !dragArea.pressed
                        NumberAnimation { duration: 100; easing.type: Easing.OutCubic }
                    }
                    Behavior on color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }
                }
            }

            MouseArea {
                id: dragArea
                anchors.fill: parent
                hoverEnabled: true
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
            text: root.muted ? "Mute" : (root.value + "%")
            color: root.muted ? root.theme.outline : root.theme.textSecondary
            font.family: root.motion.monoFamily
            font.pixelSize: 11
            font.weight: Font.Medium
        }
    }
}
