pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "ShortcutsParser.js" as Parser

// Minimal Matte Black Keyboard Shortcut Help Center (`SUPER + K`).
// Reads live bindings from ~/.config/hypr/modules/keybindings.lua.
PanelWindow {
    id: shortcutsWindow

    required property QtObject theme
    required property QtObject motion

    property bool open: false
    property bool closing: false
    property string searchQuery: ""
    property var allCategories: []
    property var filteredCategories: []

    readonly property string home: Quickshell.env("HOME")
    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (home + "/.config")
    readonly property string primaryBindingsPath: configHome + "/hypr/modules/keybindings.lua"
    readonly property string fallbackBindingsPath: Qt.resolvedUrl("../../hypr/modules/keybindings.lua").toString().replace(/^file:\/\//, "")

    readonly property int shadowPad: 16
    readonly property int overlayWidth: screen ? Math.max(460, Math.min(880, screen.width - 64)) : 820
    readonly property int overlayHeight: screen ? Math.max(360, Math.min(620, screen.height - 88)) : 560
    readonly property bool twoColumns: overlayWidth >= 680

    readonly property var columnBuckets: {
        const list = filteredCategories || []
        if (!twoColumns) {
            return { left: list, right: [] }
        }
        const left = []
        const right = []
        let leftWeight = 0
        let rightWeight = 0
        for (let i = 0; i < list.length; i++) {
            const cat = list[i]
            const w = (cat.items ? cat.items.length : 0) + 2
            if (leftWeight <= rightWeight) {
                left.push(cat)
                leftWeight += w
            } else {
                right.push(cat)
                rightWeight += w
            }
        }
        return { left: left, right: right }
    }

    visible: open || closing
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: overlayWidth + shadowPad * 2
    implicitHeight: overlayHeight + shadowPad * 2
    color: "transparent"
    surfaceFormat.opaque: false

    WlrLayershell.namespace: "minimal-shortcuts"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: overlayShell
    }

    HyprlandFocusGrab {
        active: shortcutsWindow.open
        windows: [shortcutsWindow]
        onCleared: shortcutsWindow.hideOverlay()
    }

    Timer {
        id: closeTimer
        interval: 135
        repeat: false
        onTriggered: shortcutsWindow.closing = false
    }

    function loadFromSource(rawText) {
        const text = String(rawText || "")
        if (!text.trim()) return false
        allCategories = Parser.parseKeybindings(text)
        updateFilter()
        return true
    }

    function reloadBindings() {
        const primaryText = String(primaryBindingsFile.text() || "")
        if (loadFromSource(primaryText)) return
        const fallbackText = String(fallbackBindingsFile.text() || "")
        if (loadFromSource(fallbackText)) return
        allCategories = []
        updateFilter()
    }

    function updateFilter() {
        filteredCategories = Parser.filterCategories(allCategories, searchQuery)
        if (scrollArea) {
            scrollArea.contentY = 0
        }
    }

    function scrollBy(delta) {
        if (!scrollArea) return
        const maxY = Math.max(0, scrollArea.contentHeight - scrollArea.height)
        scrollArea.contentY = Math.max(0, Math.min(maxY, scrollArea.contentY + delta))
    }

    function openOverlay() {
        closeTimer.stop()
        closing = false
        searchQuery = ""
        searchInput.text = ""
        primaryBindingsFile.reload()
        reloadBindings()
        open = true
        Qt.callLater(function() {
            if (shortcutsWindow.open) {
                searchInput.forceActiveFocus()
            }
        })
    }

    function hideOverlay() {
        if (!open) return
        open = false
        closing = true
        closeTimer.restart()
    }

    function toggleOverlay() {
        if (open) hideOverlay()
        else openOverlay()
    }

    FileView {
        id: primaryBindingsFile
        path: shortcutsWindow.primaryBindingsPath
        preload: true
        watchChanges: true
        printErrors: false
        onLoaded: shortcutsWindow.reloadBindings()
        onFileChanged: reload()
    }

    FileView {
        id: fallbackBindingsFile
        path: shortcutsWindow.fallbackBindingsPath
        preload: true
        watchChanges: true
        printErrors: false
        onLoaded: shortcutsWindow.reloadBindings()
        onFileChanged: reload()
    }

    component KeyCapRow: Row {
        id: capRow
        required property QtObject theme
        required property QtObject motion
        property var keys: []
        property var altKeys: null
        spacing: 4

        Repeater {
            model: capRow.keys || []
            delegate: Rectangle {
                id: keyCapRect
                required property var modelData
                height: 21
                width: Math.max(22, keyLabel.implicitWidth + 12)
                radius: 6
                color: capRow.theme.glassTile
                border.width: 1
                border.color: capRow.theme.glassRimBright

                Text {
                    id: keyLabel
                    anchors.centerIn: parent
                    text: String(keyCapRect.modelData)
                    color: "#e6ebf5"
                    font.family: capRow.motion.monoFamily
                    font.pixelSize: 10.5
                    font.weight: Font.Medium
                }
            }
        }

        Text {
            visible: !!(capRow.altKeys && capRow.altKeys.length > 0)
            height: 21
            verticalAlignment: Text.AlignVCenter
            text: "/"
            color: capRow.theme.outline
            font.family: capRow.motion.monoFamily
            font.pixelSize: 10
        }

        Repeater {
            model: capRow.altKeys || []
            delegate: Rectangle {
                id: altKeyCapRect
                required property var modelData
                height: 21
                width: Math.max(22, altKeyLabel.implicitWidth + 12)
                radius: 6
                color: capRow.theme.glassTile
                border.width: 1
                border.color: capRow.theme.glassRimBright

                Text {
                    id: altKeyLabel
                    anchors.centerIn: parent
                    text: String(altKeyCapRect.modelData)
                    color: "#e6ebf5"
                    font.family: capRow.motion.monoFamily
                    font.pixelSize: 10.5
                    font.weight: Font.Medium
                }
            }
        }
    }

    component CategoryCard: Rectangle {
        id: catCard
        required property QtObject theme
        required property QtObject motion
        required property var categoryData
        Layout.fillWidth: true
        implicitHeight: cardCol.implicitHeight + 22
        radius: catCard.motion.cardRadius
        color: catCard.theme.glassBg
        border.width: 1
        border.color: catCard.theme.glassRimSoft

        ColumnLayout {
            id: cardCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 12
            anchors.topMargin: 10
            spacing: 6

            RowLayout {
                Layout.fillWidth: true
                spacing: 7

                Text {
                    text: catCard.categoryData.icon || "󰌌"
                    color: catCard.theme.primary
                    font.family: catCard.motion.iconFamily
                    font.pixelSize: 13
                    verticalAlignment: Text.AlignVCenter
                }

                Text {
                    Layout.fillWidth: true
                    text: catCard.categoryData.title
                    color: catCard.theme.textPrimary
                    font.family: catCard.motion.fontFamily
                    font.pixelSize: 12.5
                    font.weight: Font.DemiBold
                    font.letterSpacing: -0.15
                    elide: Text.ElideRight
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: catCard.theme.glassRimSoft
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Repeater {
                    model: catCard.categoryData.items || []
                    delegate: RowLayout {
                        id: shortcutRow
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        spacing: 10

                        Text {
                            Layout.fillWidth: true
                            text: shortcutRow.modelData.description
                            color: catCard.theme.textSecondary
                            font.family: catCard.motion.fontFamily
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            verticalAlignment: Text.AlignVCenter
                        }

                        KeyCapRow {
                            Layout.alignment: Qt.AlignVCenter
                            theme: catCard.theme
                            motion: catCard.motion
                            keys: shortcutRow.modelData.keys || []
                            altKeys: shortcutRow.modelData.altKeys || null
                        }
                    }
                }
            }
        }
    }

    Item {
        id: animContainer
        anchors.fill: parent
        opacity: shortcutsWindow.open ? 1.0 : 0.0
        scale: shortcutsWindow.open ? 1.0 : 0.975
        transformOrigin: Item.Center

        Behavior on opacity {
            NumberAnimation {
                duration: shortcutsWindow.open ? 130 : 100
                easing.type: shortcutsWindow.open ? Easing.OutCubic : Easing.InCubic
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: shortcutsWindow.open ? 135 : 105
                easing.type: shortcutsWindow.open ? Easing.OutCubic : Easing.InCubic
            }
        }

        GlassSurface {
            id: overlayShell
            theme: shortcutsWindow.theme
            motion: shortcutsWindow.motion
            elevated: true
            topAttached: false
            cornerRadius: 18

            anchors.centerIn: parent
            width: shortcutsWindow.overlayWidth
            height: shortcutsWindow.overlayHeight

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 12

                // Header: Title, inline search filter, close hint + button
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    ColumnLayout {
                        spacing: 1

                        Text {
                            text: "Keyboard Shortcuts"
                            color: shortcutsWindow.theme.textPrimary
                            font.family: shortcutsWindow.motion.fontFamily
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            font.letterSpacing: -0.2
                        }

                        Text {
                            text: "Press Super + K or Esc to close"
                            color: shortcutsWindow.theme.outline
                            font.family: shortcutsWindow.motion.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: shortcutsWindow.twoColumns ? 240 : 170
                        Layout.preferredHeight: 32
                        radius: shortcutsWindow.motion.controlRadius
                        color: shortcutsWindow.theme.glassTile
                        border.width: 1
                        border.color: searchInput.activeFocus
                            ? shortcutsWindow.theme.accentBorder
                            : shortcutsWindow.theme.glassBorder

                        Behavior on border.color {
                            ColorAnimation { duration: 120; easing.type: Easing.OutQuad }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 7

                            Text {
                                text: ""
                                color: searchInput.activeFocus
                                    ? shortcutsWindow.theme.textPrimary
                                    : shortcutsWindow.theme.outline
                                font.family: shortcutsWindow.motion.iconFamily
                                font.pixelSize: 12
                            }

                            Item {
                                Layout.fillWidth: true
                                Layout.fillHeight: true

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    text: "Filter shortcuts…"
                                    color: shortcutsWindow.theme.outline
                                    font.family: shortcutsWindow.motion.fontFamily
                                    font.pixelSize: 12
                                    visible: searchInput.text === ""
                                }

                                TextInput {
                                    id: searchInput
                                    anchors.fill: parent
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: shortcutsWindow.theme.textPrimary
                                    selectionColor: "#263245"
                                    selectedTextColor: "#ffffff"
                                    font.family: shortcutsWindow.motion.fontFamily
                                    font.pixelSize: 12
                                    selectByMouse: true
                                    clip: true

                                    onTextChanged: {
                                        shortcutsWindow.searchQuery = text
                                        shortcutsWindow.updateFilter()
                                    }

                                    Keys.onPressed: function(event) {
                                        const ctrl = !!(event.modifiers & Qt.ControlModifier)
                                        if (event.key === Qt.Key_Escape) {
                                            shortcutsWindow.hideOverlay()
                                            event.accepted = true
                                        } else if (ctrl && event.key === Qt.Key_U) {
                                            searchInput.text = ""
                                            event.accepted = true
                                        } else if (event.key === Qt.Key_Down) {
                                            shortcutsWindow.scrollBy(48)
                                            event.accepted = true
                                        } else if (event.key === Qt.Key_Up) {
                                            shortcutsWindow.scrollBy(-48)
                                            event.accepted = true
                                        } else if (event.key === Qt.Key_PageDown) {
                                            shortcutsWindow.scrollBy(180)
                                            event.accepted = true
                                        } else if (event.key === Qt.Key_PageUp) {
                                            shortcutsWindow.scrollBy(-180)
                                            event.accepted = true
                                        }
                                    }
                                }
                            }
                        }
                    }

                    PillButton {
                        theme: shortcutsWindow.theme
                        motion: shortcutsWindow.motion
                        icon: "✕"
                        iconSize: 11
                        neutralChrome: true
                        accentColor: shortcutsWindow.theme.textSecondary
                        horizontalPadding: 8
                        verticalPadding: 6
                        onClicked: shortcutsWindow.hideOverlay()
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: shortcutsWindow.theme.glassBorder
                }

                // Scrollable categorized shortcut grid
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Flickable {
                        id: scrollArea
                        anchors.fill: parent
                        clip: true
                        contentWidth: width
                        contentHeight: columnsRow.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        visible: shortcutsWindow.filteredCategories.length > 0

                        RowLayout {
                            id: columnsRow
                            width: scrollArea.width
                            spacing: 12

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                Repeater {
                                    model: shortcutsWindow.columnBuckets.left
                                    delegate: CategoryCard {
                                        id: leftCardDelegate
                                        required property var modelData
                                        theme: shortcutsWindow.theme
                                        motion: shortcutsWindow.motion
                                        categoryData: leftCardDelegate.modelData
                                    }
                                }
                            }

                            ColumnLayout {
                                visible: shortcutsWindow.twoColumns && shortcutsWindow.columnBuckets.right.length > 0
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignTop
                                spacing: 10

                                Repeater {
                                    model: shortcutsWindow.columnBuckets.right
                                    delegate: CategoryCard {
                                        id: rightCardDelegate
                                        required property var modelData
                                        theme: shortcutsWindow.theme
                                        motion: shortcutsWindow.motion
                                        categoryData: rightCardDelegate.modelData
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        visible: shortcutsWindow.filteredCategories.length === 0
                        anchors.centerIn: parent
                        text: shortcutsWindow.allCategories.length === 0
                            ? "No keybindings found in ~/.config/hypr/modules/keybindings.lua"
                            : "No matching shortcuts"
                        color: shortcutsWindow.theme.textSecondary
                        font.family: shortcutsWindow.motion.fontFamily
                        font.pixelSize: 12.5
                    }
                }
            }
        }
    }
}
