import QtQuick
import QtQuick.Layouts

// Flat matte-black slider control with solid dark-grey track and tabular mono telemetry.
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
    border.color: hovered ? theme.glassRimBright : theme.glassRimSoft
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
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
                ? root.theme.glassTilePressed
                : (iconMouse.containsMouse ? "#252934" : "#1e212a")
            border.width: 1
            border.color: iconMouse.containsMouse ? root.theme.glassRimBright : root.theme.glassBorder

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
                color: "#1e212a"
                border.width: 1
                border.color: root.theme.glassBorder

                Rectangle {
                    width: Math.max(8, parent.width * trackWrap.ratio)
                    height: parent.height
                    radius: 3.5
                    color: root.muted
                        ? "#4a4e59"
                        : (dragArea.containsMouse || dragArea.pressed
                            ? "#ffffff"
                            : "#dfe3ea")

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
