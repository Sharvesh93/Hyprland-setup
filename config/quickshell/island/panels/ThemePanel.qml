import QtQuick
import QtQuick.Layouts

// Compact horizontal theme selector panel inside the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool active: false

    readonly property int preferredWidth: 590
    readonly property int preferredHeight: theme.lastError !== "" ? 196 : 168

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "Themes"
                color: root.theme.textPrimary
                font.family: root.motion.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Text {
                text: root.theme.busy ? "Applying…" : "Dynamic Matugen presets"
                color: root.theme.busy ? root.theme.primary : root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            Repeater {
                model: root.theme.themes

                delegate: Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool isCurrent: modelData.id === root.theme.activeThemeId
                    readonly property var swatches: Array.isArray(modelData.swatches) ? modelData.swatches : ["#121012", "#b59790", "#a5a0b6", "#87a9b0"]
                    readonly property color bgSwatch: swatches.length > 0 ? swatches[0] : "#121012"
                    readonly property color accentSwatch: swatches.length > 1 ? swatches[1] : "#b59790"
                    readonly property bool hovered: cardMouse.containsMouse

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.motion.cardRadius
                    color: isCurrent
                        ? root.theme.accentSoft
                        : (hovered ? root.theme.glassTileHover : root.theme.glassTile)
                    border.width: isCurrent ? 1.5 : 1
                    border.color: isCurrent
                        ? root.theme.primary
                        : (hovered ? root.theme.glassBorder : Qt.rgba(1, 1, 1, 0.07))
                    scale: cardMouse.pressed ? 0.97 : 1.0

                    Behavior on color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 7

                        // Mini theme surface preview strip
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 9
                            color: card.bgSwatch
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.10)

                            // Accent bar preview inside the mini card
                            Rectangle {
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.topMargin: 8
                                width: 34
                                height: 6
                                radius: 3
                                color: card.accentSwatch
                            }

                            // Active checkmark badge
                            Rectangle {
                                visible: card.isCurrent
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 5
                                width: 15
                                height: 15
                                radius: 7.5
                                color: root.theme.primary

                                Text {
                                    anchors.centerIn: parent
                                    text: "✓"
                                    color: root.theme.textonPrimary
                                    font.pixelSize: 9
                                    font.bold: true
                                }
                            }

                            // Color swatches row
                            Row {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottomMargin: 7
                                spacing: 4

                                Repeater {
                                    model: card.swatches

                                    delegate: Rectangle {
                                        required property var modelData
                                        width: 11
                                        height: 11
                                        radius: 5.5
                                        color: modelData
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.18)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: card.modelData.name || card.modelData.id
                            color: card.isCurrent ? root.theme.primary : root.theme.textPrimary
                            font.family: root.motion.fontFamily
                            font.pixelSize: 11
                            font.weight: card.isCurrent ? Font.DemiBold : Font.Medium
                            elide: Text.ElideRight
                        }
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.theme.busy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.theme.applyTheme(card.modelData.id)
                    }
                }
            }
        }

        Rectangle {
            visible: root.theme.lastError !== ""
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            radius: 8
            color: Qt.rgba(root.theme.error.r, root.theme.error.g, root.theme.error.b, 0.18)
            border.width: 1
            border.color: root.theme.error

            Text {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                verticalAlignment: Text.AlignVCenter
                text: root.theme.lastError
                color: root.theme.error
                font.family: root.motion.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }
    }
}
