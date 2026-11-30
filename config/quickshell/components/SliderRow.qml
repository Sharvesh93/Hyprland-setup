import QtQuick
import QtQuick.Layouts

// Minimal liquid-glass slider control for volume and brightness.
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

    implicitHeight: 40
    radius: motion.cardRadius
    color: theme.glassTile
    border.width: 1
    border.color: theme.glassBorder

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 12
        spacing: 10

        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: 13
            color: root.muted ? Qt.rgba(root.theme.error.r, root.theme.error.g, root.theme.error.b, 0.2) : root.theme.accentSoft

            Text {
                anchors.centerIn: parent
                text: root.icon
                color: root.muted ? root.theme.error : root.theme.primary
                font.family: root.motion.fontFamily
                font.pixelSize: 14
            }

            MouseArea {
                anchors.fill: parent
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
                color: Qt.rgba(1, 1, 1, 0.10)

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
            Layout.preferredWidth: 34
            horizontalAlignment: Text.AlignRight
            text: root.muted ? "mute" : (root.value + "%")
            color: root.theme.textSecondary
            font.family: root.motion.fontFamily
            font.pixelSize: 11
        }
    }
}
