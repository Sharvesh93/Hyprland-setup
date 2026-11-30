import QtQuick
import QtQuick.Layouts

// Compact wallpaper selector integrated into the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool active: false
    property string searchQuery: ""

    readonly property int preferredWidth: 640
    readonly property int preferredHeight: 332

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
                Layout.preferredHeight: 30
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
                Layout.preferredWidth: 88
                Layout.preferredHeight: 30
                radius: root.motion.controlRadius
                color: randMouse.containsMouse ? root.theme.accentSoft : root.theme.glassTile
                border.width: 1
                border.color: randMouse.containsMouse ? root.theme.accentBorder : root.theme.glassBorder

                Text {
                    anchors.centerIn: parent
                    text: "⤨ Random"
                    color: root.theme.primary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 11
                    font.weight: Font.Medium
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
            cellWidth: Math.floor(width / 4)
            cellHeight: 112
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
                    radius: 11
                    clip: true
                    color: root.theme.surfaceContainer
                    border.width: isCurrent ? 2 : 1
                    border.color: isCurrent
                        ? root.theme.primary
                        : (hovered ? root.theme.glassBorder : Qt.rgba(1, 1, 1, 0.06))
                    scale: thumbMouse.pressed ? 0.97 : 1.0

                    Behavior on scale {
                        NumberAnimation { duration: 90; easing.type: Easing.OutQuad }
                    }

                    Image {
                        anchors.fill: parent
                        source: encodeURI("file://" + modelData.path)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                        sourceSize.width: 240
                        sourceSize.height: 160
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 22
                        color: Qt.rgba(0, 0, 0, 0.65)

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 7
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
                        width: 16
                        height: 16
                        radius: 8
                        color: root.theme.primary

                        Text {
                            anchors.centerIn: parent
                            text: "✓"
                            color: root.theme.textonPrimary
                            font.pixelSize: 10
                            font.bold: true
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
