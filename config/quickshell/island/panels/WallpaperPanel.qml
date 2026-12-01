import QtQuick
import QtQuick.Layouts

// Compact wallpaper selector integrated into the Dynamic Island (SUPER + TAB).
Item {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool active: false
    property string searchQuery: ""

    readonly property int preferredWidth: 640
    readonly property int preferredHeight: 336

    readonly property var filteredWallpapers: {
        const list = root.theme.wallpapers || []
        const q = root.searchQuery.trim().toLowerCase()
        if (!q) return list
        return list.filter(function(item) {
            const title = String(item.title || "").toLowerCase()
            const file = String(item.file || "").toLowerCase()
            return title.indexOf(q) !== -1 || file.indexOf(q) !== -1
        })
    }

    onActiveChanged: {
        if (active) {
            searchQuery = ""
            searchInput.text = ""
            theme.loadWallpapers()
        }
    }

    function focusSearch() {
        searchInput.forceActiveFocus()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                radius: root.motion.controlRadius
                color: root.theme.glassTile
                border.width: 1
                border.color: searchInput.activeFocus ? root.theme.accentBorder : root.theme.glassBorder

                Text {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: Text.AlignVCenter
                    text: "Filter wallpapers…"
                    color: root.theme.textSecondary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 11
                    visible: searchInput.text === ""
                }

                TextInput {
                    id: searchInput
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.theme.textPrimary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 11
                    selectByMouse: true
                    clip: true
                    onTextChanged: root.searchQuery = text
                }
            }

            Rectangle {
                Layout.preferredWidth: 96
                Layout.preferredHeight: 32
                radius: root.motion.controlRadius
                color: randMouse.pressed
                    ? root.theme.glassTilePressed
                    : (randMouse.containsMouse ? root.theme.glassTileHover : root.theme.glassTile)
                border.width: 1
                border.color: randMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.14)

                Text {
                    anchors.centerIn: parent
                    text: "⤨ Random"
                    color: randMouse.containsMouse ? "#ffffff" : root.theme.textPrimary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 12
                    font.weight: Font.Medium
                    verticalAlignment: Text.AlignVCenter
                }

                MouseArea {
                    id: randMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.theme.busy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.theme.applyRandomWallpaper()
                }
            }
        }

        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            readonly property int columns: Math.max(2, Math.floor(width / 145))
            cellWidth: Math.floor(width / columns)
            cellHeight: 114
            model: root.filteredWallpapers

            delegate: Item {
                required property var modelData
                width: grid.cellWidth
                height: grid.cellHeight

                readonly property bool isCurrent: !!modelData.active || modelData.path === root.theme.currentWallpaper
                readonly property bool hovered: thumbMouse.containsMouse

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 12
                    clip: true
                    color: root.theme.surfaceContainer
                    border.width: isCurrent ? 1.5 : 1
                    border.color: isCurrent
                        ? root.theme.primary
                        : (hovered ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.14))

                    Behavior on border.color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }

                    Image {
                        anchors.fill: parent
                        source: encodeURI("file://" + modelData.path)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        sourceSize.width: 260
                        sourceSize.height: 170
                    }

                    // Frosted glass bottom label bar
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 24
                        color: Qt.rgba(0, 0, 0, 0.56)

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            verticalAlignment: Text.AlignVCenter
                            text: modelData.title || modelData.file
                            color: "#f3f1f0"
                            font.family: root.motion.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        visible: isCurrent
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 6
                        width: 17
                        height: 17
                        radius: 8.5
                        color: root.theme.primary

                        Text {
                            anchors.centerIn: parent
                            text: "✓"
                            color: "#ffffff"
                            font.pixelSize: 10
                            font.bold: true
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter
                        }
                    }

                    MouseArea {
                        id: thumbMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.theme.busy
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.theme.applyWallpaper(modelData.path)
                    }
                }
            }
        }

        Text {
            visible: root.filteredWallpapers.length === 0
            Layout.alignment: Qt.AlignHCenter
            text: "No matching wallpapers in ~/Pictures/Wallpapers"
            color: root.theme.textSecondary
            font.family: root.motion.fontFamily
            font.pixelSize: 11
        }
    }
}
