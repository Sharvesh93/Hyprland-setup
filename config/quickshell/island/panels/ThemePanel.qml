import QtQuick
import QtQuick.Layouts

// Compact horizontal theme selector inside the Dynamic Island (SUPER + SHIFT + SPACE).
Item {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool active: false
    property int selectedIndex: 0

    signal dismiss()

    readonly property int preferredWidth: 600
    readonly property int preferredHeight: theme.lastError !== "" ? 196 : 168

    function syncSelectedToActive() {
        const list = root.theme.themes || []
        if (list.length === 0) {
            selectedIndex = -1
            return
        }
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === root.theme.activeThemeId) {
                selectedIndex = i
                return
            }
        }
        if (selectedIndex < 0 || selectedIndex >= list.length) {
            selectedIndex = 0
        }
    }

    function activateFocus() {
        syncSelectedToActive()
        Qt.callLater(function() {
            if (root.active) {
                themeFocusScope.forceActiveFocus()
            }
        })
    }

    function moveSelection(delta) {
        const list = root.theme.themes || []
        if (list.length === 0) return
        const base = (selectedIndex >= 0 && selectedIndex < list.length) ? selectedIndex : 0
        selectedIndex = (base + delta + list.length) % list.length
    }

    function applySelected() {
        const list = root.theme.themes || []
        if (root.theme.busy || selectedIndex < 0 || selectedIndex >= list.length) return
        const item = list[selectedIndex]
        if (item && item.id) {
            root.theme.applyTheme(item.id)
        }
    }

    onActiveChanged: {
        if (active) {
            activateFocus()
        }
    }

    Connections {
        target: root.theme
        function onThemesChanged() {
            if (root.active) root.syncSelectedToActive()
        }
        function onActiveThemeIdChanged() {
            if (root.active) root.syncSelectedToActive()
        }
    }

    FocusScope {
        id: themeFocusScope
        anchors.fill: parent
        focus: root.active

        Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Left || event.key === Qt.Key_Up) {
                root.moveSelection(-1)
                event.accepted = true
            } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down) {
                root.moveSelection(1)
                event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                root.applySelected()
                event.accepted = true
            } else if (event.key === Qt.Key_Escape) {
                root.dismiss()
                event.accepted = true
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: root.theme.busy
                        ? "Applying theme…"
                        : "Select preset (←/→ navigate · Enter apply · Esc close)"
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
                        required property int index
                        readonly property bool isCurrent: modelData.id === root.theme.activeThemeId
                        readonly property bool isSelected: index === root.selectedIndex
                        readonly property var swatches: (modelData && modelData.swatches && modelData.swatches.length > 0)
                            ? modelData.swatches
                            : ["#0d0f14", "#6b9eff", "#aeb6c4", "#7fb6d4"]
                        readonly property color bgSwatch: swatches.length > 0 ? swatches[0] : "#0d0f14"
                        readonly property color accentSwatch: swatches.length > 1 ? swatches[1] : "#6b9eff"
                        readonly property bool hovered: cardMouse.containsMouse

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: root.motion.cardRadius
                        color: isSelected
                            ? Qt.rgba(1, 1, 1, 0.14)
                            : (isCurrent
                                ? Qt.rgba(1, 1, 1, 0.10)
                                : (cardMouse.pressed
                                    ? root.theme.glassTilePressed
                                    : (hovered ? root.theme.glassTileHover : root.theme.glassTile)))
                        border.width: isSelected ? 2 : (isCurrent ? 1.5 : 1)
                        border.color: isSelected
                            ? root.theme.primary
                            : (isCurrent
                                ? root.theme.accentBorder
                                : (hovered ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.13)))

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
                                color: (card.isSelected || card.isCurrent) ? "#ffffff" : root.theme.textPrimary
                                font.family: root.motion.fontFamily
                                font.pixelSize: 12
                                font.weight: (card.isSelected || card.isCurrent) ? Font.Medium : Font.Normal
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
                            onEntered: {
                                root.selectedIndex = card.index
                                themeFocusScope.forceActiveFocus()
                            }
                            onClicked: {
                                root.selectedIndex = card.index
                                root.theme.applyTheme(card.modelData.id)
                            }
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
}
