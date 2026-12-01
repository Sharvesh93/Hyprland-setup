import QtQuick
import QtQuick.Layouts

// Compact horizontal theme selector inside the Dynamic Island (SUPER + SHIFT + SPACE).
Item {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool active: false

    readonly property int preferredWidth: 600
    readonly property int preferredHeight: theme.lastError !== "" ? 196 : 168

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: root.theme.busy ? "Applying theme…" : "Select preset (updates wallpaper & palette)"
                color: root.theme.busy ? root.theme.primary : root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 12
                font.weight: Font.Normal
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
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
                    readonly property var swatches: (modelData && modelData.swatches && modelData.swatches.length > 0)
                        ? modelData.swatches
                        : ["#0d0f14", "#6b9eff", "#aeb6c4", "#7fb6d4"]
                    readonly property color bgSwatch: swatches.length > 0 ? swatches[0] : "#0d0f14"
                    readonly property color accentSwatch: swatches.length > 1 ? swatches[1] : "#6b9eff"
                    readonly property bool hovered: cardMouse.containsMouse

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    radius: root.motion.cardRadius
                    color: isCurrent
                        ? Qt.rgba(1, 1, 1, 0.11)
                        : (cardMouse.pressed
                            ? root.theme.glassTilePressed
                            : (hovered ? root.theme.glassTileHover : root.theme.glassTile))
                    border.width: isCurrent ? 1.5 : 1
                    border.color: isCurrent
                        ? root.theme.accentBorder
                        : (hovered ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.13))

                    Behavior on color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 7

                        // Mini glass surface preview
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 10
                            color: card.bgSwatch
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.14)
                            clip: true

                            // Subtle specular reflection across preview card
                            Rectangle {
                                anchors.fill: parent
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                                    GradientStop { position: 0.45; color: "transparent" }
                                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.18) }
                                }
                            }

                            // Mini floating pill preview
                            Rectangle {
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.topMargin: 9
                                width: 38
                                height: 7
                                radius: 3.5
                                color: card.accentSwatch
                            }

                            // Active checkmark badge
                            Rectangle {
                                visible: card.isCurrent
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 5
                                width: 16
                                height: 16
                                radius: 8
                                color: root.theme.primary

                                Text {
                                    anchors.centerIn: parent
                                    text: "✓"
                                    color: "#ffffff"
                                    font.pixelSize: 9
                                    font.bold: true
                                    verticalAlignment: Text.AlignVCenter
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            // Color swatches row
                            Row {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottomMargin: 8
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
                                        border.color: Qt.rgba(1, 1, 1, 0.22)
                                    }
                                }
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: card.modelData.name || card.modelData.id
                            color: card.isCurrent ? "#ffffff" : root.theme.textPrimary
                            font.family: root.motion.fontFamily
                            font.pixelSize: 12
                            font.weight: card.isCurrent ? Font.Medium : Font.Normal
                            font.letterSpacing: -0.1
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
