import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "FuzzySearch.js" as Fuzzy

// Minimal Matte Black FZF Launcher (`SUPER + Space`).
// Displays only a compact search bar initially and reveals fzf-ranked results as you type.
PanelWindow {
    id: launcherWindow

    required property QtObject theme
    required property QtObject motion

    property bool open: false
    property bool closing: false
    property bool snapSelection: true
    property string searchQuery: ""
    property int selectedIndex: -1
    property var allApps: []
    property var filteredApps: []
    property var launchHistory: ({})

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
    readonly property string historyPath: stateHome + "/minimal-arch/launcher-history.json"

    readonly property bool hasQuery: searchQuery.trim() !== ""
    readonly property int paletteWidth: 440
    readonly property int shadowPad: 16
    readonly property int searchBarHeight: 44
    readonly property int listPadVertical: 8
    readonly property int rowHeight: 38
    readonly property int maxVisibleRows: 6

    readonly property int visibleRows: hasQuery ? Math.max(1, Math.min(maxVisibleRows, filteredApps.length)) : 0
    readonly property int listAreaHeight: !hasQuery ? 0 : (filteredApps.length === 0 ? 44 : (visibleRows * rowHeight))
    readonly property int targetPaletteHeight: searchBarHeight + (hasQuery ? (listPadVertical + listAreaHeight) : 0)
    readonly property int maxPaletteHeight: searchBarHeight + listPadVertical + (maxVisibleRows * rowHeight)

    visible: open || closing
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: paletteWidth + shadowPad * 2
    implicitHeight: maxPaletteHeight + shadowPad * 2
    color: "transparent"
    surfaceFormat.opaque: false

    WlrLayershell.namespace: "minimal-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: paletteShell
    }

    HyprlandFocusGrab {
        active: launcherWindow.open
        windows: [launcherWindow]
        onCleared: launcherWindow.hidePalette()
    }

    Timer {
        id: closeTimer
        interval: 135
        repeat: false
        onTriggered: launcherWindow.closing = false
    }

    FileView {
        id: historyFile
        path: launcherWindow.historyPath
        preload: true
        printErrors: false
        onLoaded: {
            try {
                const parsed = JSON.parse(String(text() || "{}"))
                if (parsed && typeof parsed === "object") {
                    launcherWindow.launchHistory = parsed
                }
            } catch (e) {}
        }
    }

    function saveHistory() {
        const payload = JSON.stringify(launcherWindow.launchHistory)
        Quickshell.execDetached([
            "sh", "-c",
            "mkdir -p \"$(dirname \"$1\")\" && printf '%s' \"$2\" > \"$1\"",
            "save-launcher-history",
            launcherWindow.historyPath,
            payload
        ])
    }

    function rebuildApps() {
        const raw = DesktopEntries.applications ? DesktopEntries.applications.values : []
        const seen = {}
        const list = []
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i]
            if (!d || d.noDisplay || !d.name) continue
            const id = d.id || d.name
            if (seen[id]) continue
            seen[id] = true

            const generic = String(d.genericName || "").trim()
            const comment = String(d.comment || "").trim()
            let desc = ""
            if (generic && generic.toLowerCase() !== d.name.toLowerCase()) {
                desc = generic
            } else if (comment && comment.toLowerCase() !== d.name.toLowerCase()) {
                desc = comment
            }

            const kw = Array.isArray(d.keywords) ? d.keywords.join(" ") : ""
            const cats = Array.isArray(d.categories) ? d.categories.join(" ") : ""
            list.push({
                entry: d,
                id: id,
                name: d.name,
                description: desc,
                icon: d.icon || "",
                runInTerminal: !!d.runInTerminal,
                searchMeta: (id + " " + kw + " " + cats).trim()
            })
        }
        allApps = list
        updateFilter()
    }

    function updateFilter() {
        snapSelection = true
        if (!hasQuery) {
            filteredApps = []
            selectedIndex = -1
            resultsList.currentIndex = -1
            return
        }
        const matched = Fuzzy.searchEntries(allApps, searchQuery, launchHistory, "#9fc4ff")
        filteredApps = matched
        selectedIndex = matched.length > 0 ? 0 : -1
        resultsList.currentIndex = selectedIndex
        if (selectedIndex >= 0) {
            resultsList.positionViewAtIndex(0, ListView.Beginning)
        }
        Qt.callLater(function() {
            launcherWindow.snapSelection = false
        })
    }

    function moveSelection(delta) {
        const count = filteredApps.length
        if (count <= 0) return
        snapSelection = false
        const base = (selectedIndex >= 0 && selectedIndex < count) ? selectedIndex : 0
        let next = base + delta
        if (delta === -1 && next < 0) next = count - 1
        else if (delta === 1 && next >= count) next = 0
        else next = Math.max(0, Math.min(count - 1, next))

        selectedIndex = next
        resultsList.currentIndex = next
        resultsList.positionViewAtIndex(next, ListView.Contain)
    }

    function launchEntry(item) {
        if (!item || !item.entry) return
        const nextHist = Object.assign({}, launchHistory)
        nextHist[item.id] = (nextHist[item.id] || 0) + 1
        launchHistory = nextHist
        saveHistory()
        hidePalette()

        if (item.runInTerminal && item.entry.command && item.entry.command.length > 0) {
            const cmd = ["kitty"]
            for (let i = 0; i < item.entry.command.length; i++) {
                cmd.push(item.entry.command[i])
            }
            Quickshell.execDetached(cmd)
        } else {
            item.entry.execute()
        }
    }

    function launchSelected() {
        if (selectedIndex >= 0 && selectedIndex < filteredApps.length) {
            launchEntry(filteredApps[selectedIndex])
        }
    }

    function openPalette() {
        closeTimer.stop()
        closing = false
        searchQuery = ""
        searchInput.text = ""
        rebuildApps()
        open = true
        Qt.callLater(function() {
            if (launcherWindow.open) {
                searchInput.forceActiveFocus()
            }
        })
    }

    function hidePalette() {
        if (!open) return
        open = false
        closing = true
        closeTimer.restart()
    }

    function togglePalette() {
        if (open) hidePalette()
        else openPalette()
    }

    Connections {
        target: DesktopEntries.applications
        function onValuesChanged() {
            if (launcherWindow.open) {
                launcherWindow.rebuildApps()
            }
        }
    }

    Component.onCompleted: rebuildApps()

    Item {
        id: animContainer
        anchors.fill: parent
        opacity: launcherWindow.open ? 1.0 : 0.0
        scale: launcherWindow.open ? 1.0 : 0.975
        transformOrigin: Item.Top

        Behavior on opacity {
            NumberAnimation {
                duration: launcherWindow.open ? 130 : 100
                easing.type: launcherWindow.open ? Easing.OutCubic : Easing.InCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: launcherWindow.open ? 135 : 105
                easing.type: launcherWindow.open ? Easing.OutCubic : Easing.InCubic
            }
        }

        GlassSurface {
            id: paletteShell
            theme: launcherWindow.theme
            motion: launcherWindow.motion
            elevated: true
            topAttached: false
            cornerRadius: 16

            // Anchored to top + shadowPad so search input never shifts vertically as results change
            anchors.top: parent.top
            anchors.topMargin: launcherWindow.shadowPad
            anchors.horizontalCenter: parent.horizontalCenter
            width: launcherWindow.paletteWidth
            height: launcherWindow.targetPaletteHeight

            Behavior on height {
                NumberAnimation { duration: 95; easing.type: Easing.OutCubic }
            }

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // 1. Compact Search Area
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: launcherWindow.searchBarHeight

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        spacing: 10

                        Text {
                            text: ""
                            color: searchInput.activeFocus ? "#b8cce6" : "#7e8694"
                            font.family: launcherWindow.motion.iconFamily
                            font.pixelSize: 14
                            verticalAlignment: Text.AlignVCenter

                            Behavior on color {
                                ColorAnimation { duration: 120; easing.type: Easing.OutQuad }
                            }
                        }

                        Item {
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            Text {
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: "Search applications…"
                                color: "#767e8c"
                                font.family: launcherWindow.motion.fontFamily
                                font.pixelSize: 14
                                font.letterSpacing: -0.15
                                visible: searchInput.text === ""
                            }

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                color: "#f2f3f5"
                                selectionColor: "#263245"
                                selectedTextColor: "#ffffff"
                                font.family: launcherWindow.motion.fontFamily
                                font.pixelSize: 14
                                font.letterSpacing: -0.15
                                selectByMouse: true
                                clip: true
                                cursorVisible: activeFocus && launcherWindow.open

                                cursorDelegate: Rectangle {
                                    width: 2
                                    radius: 1
                                    color: "#a8c6f0"
                                    visible: searchInput.activeFocus && launcherWindow.open

                                    SequentialAnimation on opacity {
                                        running: searchInput.activeFocus && launcherWindow.open
                                        loops: Animation.Infinite
                                        NumberAnimation { from: 0.95; to: 0.15; duration: 500; easing.type: Easing.InOutQuad }
                                        NumberAnimation { from: 0.15; to: 0.95; duration: 500; easing.type: Easing.InOutQuad }
                                    }
                                }

                                onTextChanged: {
                                    launcherWindow.searchQuery = text
                                    launcherWindow.updateFilter()
                                }

                                Keys.onPressed: function(event) {
                                    const ctrl = !!(event.modifiers & Qt.ControlModifier)
                                    if (event.key === Qt.Key_Up || (ctrl && (event.key === Qt.Key_K || event.key === Qt.Key_P))) {
                                        launcherWindow.moveSelection(-1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Down || (ctrl && (event.key === Qt.Key_J || event.key === Qt.Key_N))) {
                                        launcherWindow.moveSelection(1)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_PageUp) {
                                        launcherWindow.moveSelection(-6)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_PageDown) {
                                        launcherWindow.moveSelection(6)
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        launcherWindow.launchSelected()
                                        event.accepted = true
                                    } else if (event.key === Qt.Key_Escape) {
                                        launcherWindow.hidePalette()
                                        event.accepted = true
                                    } else if (ctrl && event.key === Qt.Key_U) {
                                        searchInput.text = ""
                                        event.accepted = true
                                    } else if (ctrl && event.key === Qt.Key_W) {
                                        const pos = searchInput.cursorPosition
                                        if (pos > 0) {
                                            const before = searchInput.text.slice(0, pos).replace(/\s+$/, "")
                                            const cut = before.lastIndexOf(" ")
                                            const nextPos = cut >= 0 ? cut + 1 : 0
                                            searchInput.text = searchInput.text.slice(0, nextPos) + searchInput.text.slice(pos)
                                            searchInput.cursorPosition = nextPos
                                        }
                                        event.accepted = true
                                    }
                                }
                            }
                        }
                    }

                    // Subtle focus hairline along search bottom (shown only when results area is open)
                    Rectangle {
                        visible: launcherWindow.hasQuery
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        height: 1
                        color: searchInput.activeFocus ? "#323846" : "#1e2028"

                        Behavior on color {
                            ColorAnimation { duration: 140; easing.type: Easing.OutQuad }
                        }
                    }
                }

                // 2. Minimal Fuzzy Results List (hidden when query is empty)
                Item {
                    visible: launcherWindow.hasQuery
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 4
                    Layout.bottomMargin: 4

                    ListView {
                        id: resultsList
                        anchors.fill: parent
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        visible: launcherWindow.filteredApps.length > 0
                        model: launcherWindow.filteredApps
                        currentIndex: launcherWindow.selectedIndex
                        highlightFollowsCurrentItem: false

                        // Flat matte-black selection highlight (positional glide only, unchanged behavior)
                        Rectangle {
                            id: selectionHighlight
                            parent: resultsList.contentItem
                            z: -1
                            visible: launcherWindow.selectedIndex >= 0 && launcherWindow.filteredApps.length > 0
                            x: 8
                            width: Math.max(0, resultsList.width - 16)
                            height: Math.max(24, launcherWindow.rowHeight - 2)
                            y: launcherWindow.selectedIndex >= 0
                                ? (launcherWindow.selectedIndex * launcherWindow.rowHeight + 1)
                                : 1
                            radius: 8
                            color: "#181a21"
                            border.width: 1
                            border.color: "#2a2e38"

                            Behavior on y {
                                enabled: !launcherWindow.snapSelection
                                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }

                            // Subtle matte left indicator bar
                            Rectangle {
                                anchors.left: parent.left
                                anchors.leftMargin: 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: Math.max(12, parent.height - 16)
                                radius: 1
                                color: "#9fc4ff"
                            }
                        }

                        delegate: Item {
                            id: rowItem
                            required property var modelData
                            required property int index

                            readonly property bool isSelected: index === launcherWindow.selectedIndex
                            readonly property bool hovered: rowMouse.containsMouse
                            readonly property string resolvedIcon: {
                                const ic = modelData.icon
                                if (!ic) return ""
                                if (ic.indexOf("/") === 0 || ic.indexOf("file://") === 0) {
                                    return Quickshell.iconPath(ic)
                                }
                                return Quickshell.hasThemeIcon(ic) ? Quickshell.iconPath(ic) : ""
                            }

                            width: resultsList.width
                            height: launcherWindow.rowHeight

                            // Subtle hover tint when not selected
                            Rectangle {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8
                                anchors.topMargin: 1
                                anchors.bottomMargin: 1
                                radius: 8
                                color: (!rowItem.isSelected && rowItem.hovered)
                                    ? "#13151b"
                                    : "transparent"

                                Behavior on color {
                                    ColorAnimation { duration: 85; easing.type: Easing.OutQuad }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                spacing: 10

                                // Small crisp icon inside quiet matte icon well
                                Rectangle {
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 6
                                    color: rowItem.isSelected ? "#20232d" : "transparent"

                                    Behavior on color {
                                        ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                                    }

                                    Image {
                                        id: appIcon
                                        anchors.centerIn: parent
                                        width: 18
                                        height: 18
                                        source: rowItem.resolvedIcon
                                        sourceSize.width: 18
                                        sourceSize.height: 18
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                        mipmap: true
                                        visible: rowItem.resolvedIcon !== "" && status === Image.Ready
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: !appIcon.visible
                                        text: "󰣆"
                                        color: rowItem.isSelected ? "#b8cce6" : "#7e8694"
                                        font.family: launcherWindow.motion.iconFamily
                                        font.pixelSize: 13

                                        Behavior on color {
                                            ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                // Two-tier editorial typography (auto-centered when description is absent)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 0

                                    Text {
                                        textFormat: Text.RichText
                                        text: rowItem.modelData.nameHtml
                                        color: rowItem.isSelected ? "#f5f7fa" : "#d8dde6"
                                        font.family: launcherWindow.motion.fontFamily
                                        font.pixelSize: 13
                                        font.weight: rowItem.isSelected ? Font.Medium : Font.Normal
                                        font.letterSpacing: -0.1
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true

                                        Behavior on color {
                                            ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                                        }
                                    }

                                    Text {
                                        visible: rowItem.modelData.description !== ""
                                        text: rowItem.modelData.description
                                        color: rowItem.isSelected ? "#9ba4b4" : "#737b88"
                                        font.family: launcherWindow.motion.fontFamily
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true

                                        Behavior on color {
                                            ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                Text {
                                    visible: rowItem.modelData.runInTerminal
                                    Layout.alignment: Qt.AlignVCenter
                                    text: "Terminal"
                                    color: "#737b88"
                                    font.family: launcherWindow.motion.monoFamily
                                    font.pixelSize: 10
                                }
                            }

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: {
                                    launcherWindow.snapSelection = false
                                    launcherWindow.selectedIndex = rowItem.index
                                    resultsList.currentIndex = rowItem.index
                                }
                                onClicked: launcherWindow.launchEntry(rowItem.modelData)
                            }
                        }
                    }

                    Text {
                        visible: launcherWindow.filteredApps.length === 0
                        anchors.centerIn: parent
                        text: "No matching applications"
                        color: "#767e8c"
                        font.family: launcherWindow.motion.fontFamily
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
