import QtQuick
import QtQuick.Layouts

// Compact wallpaper selector integrated into the Dynamic Island (SUPER + TAB).
Item {
    id: root

    required property QtObject theme
    required property QtObject motion
    property bool active: false
    property string searchQuery: ""
    property int selectedIndex: 0

    signal dismiss()

    readonly property int preferredWidth: 640
    readonly property int preferredHeight: 336

    function toFileUrl(filePath) {
        if (!filePath) return ""
        return "file://" + String(filePath).split("/").map(function(seg) {
            return encodeURIComponent(seg)
        }).join("/")
    }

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

    function syncSelectionToCurrent() {
        const list = root.filteredWallpapers
        if (list.length === 0) {
            selectedIndex = -1
            grid.currentIndex = -1
            return
        }
        let found = -1
        for (let i = 0; i < list.length; i++) {
            const item = list[i]
            if (item && (item.active || item.path === root.theme.currentWallpaper)) {
                found = i
                break
            }
        }
        selectedIndex = found >= 0 ? found : 0
        grid.currentIndex = selectedIndex
        grid.positionViewAtIndex(selectedIndex, GridView.Contain)
    }

    function clampSelection() {
        const list = root.filteredWallpapers
        if (list.length === 0) {
            selectedIndex = -1
            grid.currentIndex = -1
            return
        }
        if (selectedIndex < 0 || selectedIndex >= list.length) {
            selectedIndex = 0
        }
        grid.currentIndex = selectedIndex
        grid.positionViewAtIndex(selectedIndex, GridView.Contain)
    }

    function moveSelection(delta) {
        const count = root.filteredWallpapers.length
        if (count <= 0) return
        const base = (selectedIndex >= 0 && selectedIndex < count) ? selectedIndex : 0
        const next = Math.max(0, Math.min(count - 1, base + delta))
        selectedIndex = next
        grid.currentIndex = next
        grid.positionViewAtIndex(next, GridView.Contain)
    }

    function applySelected() {
        const list = root.filteredWallpapers
        if (root.theme.busy || selectedIndex < 0 || selectedIndex >= list.length) return
        const item = list[selectedIndex]
        if (item && item.path) {
            root.theme.applyWallpaper(item.path)
        }
    }

    function activateFocus() {
        syncSelectionToCurrent()
        Qt.callLater(function() {
            if (root.active) {
                searchInput.forceActiveFocus()
            }
        })
    }

    function focusSearch() {
        activateFocus()
    }

    onActiveChanged: {
        if (active) {
            searchQuery = ""
            searchInput.text = ""
            theme.loadWallpapers()
            activateFocus()
        }
    }

    onFilteredWallpapersChanged: {
        if (root.active) {
            if (searchQuery.trim() === "") {
                syncSelectionToCurrent()
            } else {
                clampSelection()
            }
        }
    }

    FocusScope {
        id: wallpaperFocusScope
        anchors.fill: parent
        focus: root.active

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
                        text: "Filter wallpapers… (↑↓←→ navigate · Enter apply · Esc close)"
                        color: root.theme.textSecondary
                        font.family: root.motion.fontFamily
                        font.pixelSize: 11
                        elide: Text.ElideRight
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

                        Keys.onPressed: function(event) {
                            if (event.key === Qt.Key_Down) {
                                root.moveSelection(grid.columns)
                                grid.forceActiveFocus()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Up) {
                                root.moveSelection(-grid.columns)
                                grid.forceActiveFocus()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Left && (searchInput.text === "" || searchInput.cursorPosition === 0)) {
                                root.moveSelection(-1)
                                if (searchInput.text === "") grid.forceActiveFocus()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Right && (searchInput.text === "" || searchInput.cursorPosition === searchInput.text.length)) {
                                root.moveSelection(1)
                                if (searchInput.text === "") grid.forceActiveFocus()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Tab) {
                                grid.forceActiveFocus()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.applySelected()
                                event.accepted = true
                            } else if (event.key === Qt.Key_Escape) {
                                root.dismiss()
                                event.accepted = true
                            }
                        }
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
                    border.color: randMouse.containsMouse ? root.theme.glassRimBright : root.theme.glassBorder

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
                keyNavigationEnabled: false
                readonly property int columns: Math.max(2, Math.floor(width / 145))
                cellWidth: Math.floor(width / columns)
                cellHeight: 114
                model: root.filteredWallpapers

                Keys.onPressed: function(event) {
                    if (event.key === Qt.Key_Left) {
                        root.moveSelection(-1)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Right) {
                        root.moveSelection(1)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Up) {
                        root.moveSelection(-grid.columns)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Down) {
                        root.moveSelection(grid.columns)
                        event.accepted = true
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        root.applySelected()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Escape) {
                        root.dismiss()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Tab) {
                        searchInput.forceActiveFocus()
                        event.accepted = true
                    } else if (event.key === Qt.Key_Backspace) {
                        searchInput.forceActiveFocus()
                        if (searchInput.text.length > 0) {
                            searchInput.text = searchInput.text.slice(0, -1)
                        }
                        event.accepted = true
                    } else if (event.text && event.text.length === 1 && event.text >= " " &&
                               !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                        searchInput.forceActiveFocus()
                        searchInput.text += event.text
                        event.accepted = true
                    }
                }

                delegate: Item {
                    id: thumbDelegate
                    required property var modelData
                    required property int index
                    width: grid.cellWidth
                    height: grid.cellHeight

                    readonly property bool isCurrent: !!modelData.active || modelData.path === root.theme.currentWallpaper
                    readonly property bool isSelected: index === root.selectedIndex
                    readonly property bool hovered: thumbMouse.containsMouse
                    readonly property string previewPath: {
                        if (modelData.thumb && modelData.thumb !== "") return modelData.thumb
                        const p = String(modelData.path || "")
                        return /\.(png|jpe?g|bmp|gif|svg|ico)$/i.test(p) ? p : ""
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 4
                        radius: 12
                        clip: true
                        color: root.theme.surfaceContainer
                        border.width: isSelected ? 2 : (isCurrent ? 1.5 : 1)
                        border.color: isSelected
                            ? root.theme.primary
                            : (isCurrent
                                ? root.theme.batteryFull
                                : (hovered ? root.theme.glassRimBright : root.theme.glassBorder))

                        Behavior on border.color {
                            ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                        }

                        // Matte placeholder shown when preview is loading or unavailable
                        Rectangle {
                            anchors.fill: parent
                            visible: previewImage.status !== Image.Ready
                            color: "#15171d"

                            Text {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -10
                                text: "󰸉"
                                color: "#4e5463"
                                font.family: root.motion.iconFamily
                                font.pixelSize: 24
                            }
                        }

                        Image {
                            id: previewImage
                            anchors.fill: parent
                            source: thumbDelegate.previewPath !== "" ? root.toFileUrl(thumbDelegate.previewPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: true
                            sourceSize.width: 260
                            sourceSize.height: 170
                        }

                        // Matte dark bottom label bar
                        Rectangle {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: 24
                            color: isSelected ? "#1a202c" : "#111318"

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1
                                color: root.theme.glassBorder
                            }

                            Text {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                verticalAlignment: Text.AlignVCenter
                                text: modelData.title || modelData.file
                                color: isSelected ? "#ffffff" : "#f3f1f0"
                                font.family: root.motion.fontFamily
                                font.pixelSize: 10
                                font.weight: isSelected ? Font.Medium : Font.Normal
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
                            onEntered: {
                                root.selectedIndex = thumbDelegate.index
                                grid.currentIndex = thumbDelegate.index
                            }
                            onClicked: {
                                root.selectedIndex = thumbDelegate.index
                                grid.currentIndex = thumbDelegate.index
                                root.theme.applyWallpaper(modelData.path)
                            }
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
}
