import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "FuzzySearch.js" as Fuzzy

// Centered FZF-inspired Liquid Glass Command Palette (`SUPER + Space`).
// Uses DesktopEntries for native XDG discovery, real Hyprland Kawase blur via
// `minimal-launcher` layer rule, smooth adaptive sizing, and fzf-style fuzzy ranking.
PanelWindow {
    id: launcherWindow

    required property QtObject theme
    required property QtObject motion

    property bool open: false
    property bool closing: false
    property bool snapSelection: true
    property string searchQuery: ""
    property int selectedIndex: 0
    property var allApps: []
    property var filteredApps: []
    property var launchHistory: ({})

    readonly property string home: Quickshell.env("HOME")
    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || (home + "/.local/state")
    readonly property string historyPath: stateHome + "/minimal-arch/launcher-history.json"

    readonly property int paletteWidth: 580
    readonly property int shadowPad: 16
    readonly property int searchBarHeight: 54
    readonly property int sectionHeaderHeight: 26
    readonly property int dividerHeight: 2
    readonly property int listPadVertical: 8
    readonly property int rowHeight: 46
    readonly property int maxVisibleRows: 7
    readonly property int footerHeight: 32

    readonly property int visibleRows: Math.max(1, Math.min(maxVisibleRows, filteredApps.length))
    readonly property int listAreaHeight: filteredApps.length === 0 ? 58 : (visibleRows * rowHeight)
    readonly property int targetPaletteHeight: searchBarHeight + dividerHeight + (filteredApps.length > 0 ? sectionHeaderHeight : 0) + listPadVertical + listAreaHeight + footerHeight
    readonly property int maxPaletteHeight: searchBarHeight + dividerHeight + sectionHeaderHeight + listPadVertical + (maxVisibleRows * rowHeight) + footerHeight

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

        // Soft 3-tier outer depth shadow rings (alpha <= 0.12 < ignore_alpha 0.14
        // so Hyprland blurs strictly inside the rounded Liquid Glass frame).
        Rectangle {
            anchors.fill: paletteShell
            anchors.margins: -5
            radius: paletteShell.cornerRadius + 5
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(0, 0, 0, 0.05)
        }

        Rectangle {
            anchors.fill: paletteShell
            anchors.margins: -3
            radius: paletteShell.cornerRadius + 3
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(0, 0, 0, 0.08)
        }

        Rectangle {
            anchors.fill: paletteShell
            anchors.margins: -1
            radius: paletteShell.cornerRadius + 1
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, 0.12)
        }

        GlassSurface {
            id: paletteShell
            theme: launcherWindow.theme
            motion: launcherWindow.motion
            elevated: true
            topAttached: false
            cornerRadius: 20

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

                // 1. Editorial Search Area
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: launcherWindow.searchBarHeight

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 13

                        Text {
                            text: ""
                            color: searchInput.activeFocus ? "#b8cce6" : "#7e8694"
                            font.family: launcherWindow.motion.iconFamily
                            font.pixelSize: 15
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
                                font.pixelSize: 16
                                font.letterSpacing: -0.2
                                visible: searchInput.text === ""
                            }

                            TextInput {
                                id: searchInput
                                anchors.fill: parent
                                verticalAlignment: TextInput.AlignVCenter
                                color: "#f2f3f5"
                                selectionColor: Qt.rgba(0.62, 0.76, 0.98, 0.28)
                                selectedTextColor: "#ffffff"
                                font.family: launcherWindow.motion.fontFamily
                                font.pixelSize: 16
                                font.letterSpacing: -0.2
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

                        Text {
                            visible: searchInput.text !== ""
                            text: "Esc"
                            color: "#6e7684"
                            font.family: launcherWindow.motion.monoFamily
                            font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                    }

                    // Subtle editorial focus hairline along search bottom
                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        height: 1
                        color: searchInput.activeFocus
                            ? Qt.rgba(0.72, 0.82, 0.96, 0.24)
                            : Qt.rgba(1, 1, 1, 0.08)

                        Behavior on color {
                            ColorAnimation { duration: 140; easing.type: Easing.OutQuad }
                        }
                    }
                }

                // 2. Contextual Editorial Header (APPLICATIONS + quiet count)
                Item {
                    visible: launcherWindow.filteredApps.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: launcherWindow.sectionHeaderHeight

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        anchors.topMargin: 6

                        Text {
                            text: launcherWindow.searchQuery.trim() === "" ? "APPLICATIONS" : "RESULTS"
                            color: "#767e8d"
                            font.family: launcherWindow.motion.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            font.letterSpacing: 1.5
                            verticalAlignment: Text.AlignVCenter
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: launcherWindow.searchQuery.trim() === ""
                                ? String(launcherWindow.allApps.length)
                                : (launcherWindow.filteredApps.length + " of " + launcherWindow.allApps.length)
                            color: "#697180"
                            font.family: launcherWindow.motion.monoFamily
                            font.pixelSize: 10
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }

                // 3. Vertical Editorial Results List
                Item {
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

                        // Single persistent Shape-based liquid-glass morphing selection surface
                        Item {
                            id: fluidSelectionLayer
                            parent: resultsList.contentItem
                            z: -1
                            width: resultsList.width
                            height: Math.max(resultsList.height, resultsList.contentHeight)

                            readonly property bool hasSelection: launcherWindow.selectedIndex >= 0 && launcherWindow.filteredApps.length > 0
                            readonly property real targetTop: hasSelection
                                ? (launcherWindow.selectedIndex * launcherWindow.rowHeight + 1)
                                : 1
                            readonly property real targetBottom: hasSelection
                                ? (launcherWindow.selectedIndex * launcherWindow.rowHeight + launcherWindow.rowHeight - 1)
                                : (launcherWindow.rowHeight - 1)
                            readonly property real restHeight: launcherWindow.rowHeight - 2

                            property real topEdge: targetTop
                            property real bottomEdge: targetBottom
                            property real vTop: 0
                            property real vBottom: 0
                            property bool animating: false

                            function syncTarget() {
                                if (!hasSelection || launcherWindow.snapSelection) {
                                    animating = false
                                    topEdge = targetTop
                                    bottomEdge = targetBottom
                                    vTop = 0
                                    vBottom = 0
                                } else {
                                    animating = true
                                }
                            }

                            onTargetTopChanged: syncTarget()
                            onHasSelectionChanged: syncTarget()

                            FrameAnimation {
                                id: liquidFrame
                                running: fluidSelectionLayer.animating && launcherWindow.visible
                                onTriggered: {
                                    const rawDt = Math.min(0.05, Math.max(0.001, frameTime))
                                    const steps = Math.max(1, Math.ceil(rawDt / 0.008))
                                    const dt = rawDt / steps
                                    const tTop = fluidSelectionLayer.targetTop
                                    const tBot = fluidSelectionLayer.targetBottom

                                    const movingDown = (tTop > fluidSelectionLayer.topEdge + 0.4) || (tBot > fluidSelectionLayer.bottomEdge + 0.4)
                                    const movingUp = (tTop < fluidSelectionLayer.topEdge - 0.4) || (tBot < fluidSelectionLayer.bottomEdge - 0.4)

                                    // Bidirectional active springs: both edges flow together while lead stays ahead (~170-190ms)
                                    const oTop = movingUp ? 56.0 : (movingDown ? 38.0 : 52.0)
                                    const oBot = movingDown ? 56.0 : (movingUp ? 38.0 : 52.0)
                                    const zTop = movingUp ? 0.87 : 0.86
                                    const zBot = movingDown ? 0.87 : 0.86

                                    let pT = fluidSelectionLayer.topEdge
                                    let vT = fluidSelectionLayer.vTop
                                    let pB = fluidSelectionLayer.bottomEdge
                                    let vB = fluidSelectionLayer.vBottom

                                    for (let s = 0; s < steps; s++) {
                                        vT += (oTop * oTop * (tTop - pT) - 2.0 * zTop * oTop * vT) * dt
                                        pT += vT * dt
                                        vB += (oBot * oBot * (tBot - pB) - 2.0 * zBot * oBot * vB) * dt
                                        pB += vB * dt
                                    }

                                    fluidSelectionLayer.topEdge = pT
                                    fluidSelectionLayer.vTop = vT
                                    fluidSelectionLayer.bottomEdge = pB
                                    fluidSelectionLayer.vBottom = vB

                                    if (Math.abs(tTop - pT) < 0.45 &&
                                        Math.abs(tBot - pB) < 0.45 &&
                                        Math.abs(vT) < 6.0 &&
                                        Math.abs(vB) < 6.0) {
                                        fluidSelectionLayer.topEdge = tTop
                                        fluidSelectionLayer.bottomEdge = tBot
                                        fluidSelectionLayer.vTop = 0
                                        fluidSelectionLayer.vBottom = 0
                                        fluidSelectionLayer.animating = false
                                    }
                                }
                            }

                            // Derived organic droplet geometry from live edge positions & velocities
                            readonly property real drawTop: fluidSelectionLayer.topEdge
                            readonly property real drawBot: Math.max(fluidSelectionLayer.topEdge + 26, fluidSelectionLayer.bottomEdge)
                            readonly property real drawH: drawBot - drawTop
                            readonly property real elongation: Math.max(0, drawH - restHeight)
                            readonly property real stretchFactor: Math.min(1.0, elongation / 13.0)

                            readonly property real topDist: Math.abs(targetTop - topEdge)
                            readonly property real botDist: Math.abs(targetBottom - bottomEdge)
                            // Signed asymmetry: +1 = flowing down (top trailing, bot leading), -1 = flowing up
                            readonly property real flowAsym: Math.max(-1.0, Math.min(1.0,
                                (topDist - botDist) / 10.0 + (vBottom + vTop) / 620.0
                            ))

                            // Bidirectional width deformation: leading shoulders flare outward (+5px),
                            // trailing shoulders pinch inward (-14px), and mid-waist curves inward on both sides
                            readonly property real topInset: flowAsym >= 0
                                ? (12.0 + stretchFactor * flowAsym * 14.0)
                                : (12.0 - stretchFactor * (-flowAsym) * 5.0)
                            readonly property real botInset: flowAsym >= 0
                                ? (12.0 - stretchFactor * flowAsym * 5.0)
                                : (12.0 + stretchFactor * (-flowAsym) * 14.0)
                            readonly property real waistPinch: stretchFactor * 5.5

                            readonly property real leftTop: topInset
                            readonly property real rightTop: Math.max(leftTop + 40, width - topInset)
                            readonly property real leftBot: botInset
                            readonly property real rightBot: Math.max(leftBot + 40, width - botInset)

                            // Dynamic corner radii morphing on BOTH top and bottom corners
                            readonly property real rTopRaw: flowAsym >= 0
                                ? (10.0 + stretchFactor * flowAsym * 7.5)
                                : (10.0 + stretchFactor * (-flowAsym) * 5.0)
                            readonly property real rBotRaw: flowAsym >= 0
                                ? (10.0 + stretchFactor * flowAsym * 5.0)
                                : (10.0 + stretchFactor * (-flowAsym) * 7.5)
                            readonly property real rTop: Math.min(rTopRaw, drawH * 0.42)
                            readonly property real rBot: Math.min(rBotRaw, drawH * 0.42)
                            readonly property real irTop: Math.max(2, rTop - 1)
                            readonly property real irBot: Math.max(2, rBot - 1)

                            // Top and bottom curved wavefront bows (both horizontal edges flex organically)
                            readonly property real topSpan: Math.max(1.0, (rightTop - rTop) - (leftTop + rTop))
                            readonly property real botSpan: Math.max(1.0, (rightBot - rBot) - (leftBot + rBot))
                            readonly property real topCurveOffset: flowAsym >= 0
                                ? (-4.5 * stretchFactor * flowAsym)
                                : (-7.0 * stretchFactor * (-flowAsym))
                            readonly property real botCurveOffset: flowAsym >= 0
                                ? (7.0 * stretchFactor * flowAsym)
                                : (4.5 * stretchFactor * (-flowAsym))

                            // Side S-curve control Y coordinates
                            readonly property real sideSpan: Math.max(0.1, (drawBot - rBot) - (drawTop + rTop))
                            readonly property real ctrlY1: (drawTop + rTop) + sideSpan * 0.38
                            readonly property real ctrlY2: (drawTop + rTop) + sideSpan * 0.62

                            // Velocity-coupled optical caustic focus points inside the moving lens
                            readonly property real leadFocusY: flowAsym >= 0
                                ? (drawTop + drawH * (0.24 + stretchFactor * 0.26))
                                : (drawTop + drawH * (0.20 - stretchFactor * 0.06))
                            readonly property real trailFocusY: flowAsym >= 0
                                ? (drawTop + drawH * 0.78)
                                : (drawTop + drawH * (0.76 - stretchFactor * 0.24))

                            // Layer 1: Morphing cast shadow source (offset downward as glass floats above list)
                            Shape {
                                id: liquidShadowSource
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                visible: false
                                layer.enabled: true

                                readonly property real shadowOffsetY: 3.0 + fluidSelectionLayer.stretchFactor * 2.5

                                ShapePath {
                                    fillColor: Qt.rgba(0, 0, 0, 0.56)
                                    strokeColor: "transparent"
                                    strokeWidth: 0

                                    startX: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop - 1
                                    startY: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY

                                    PathCubic {
                                        x: fluidSelectionLayer.rightTop - fluidSelectionLayer.rTop + 1
                                        y: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY
                                        control1X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop) + fluidSelectionLayer.topSpan * 0.28
                                        control1Y: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY + fluidSelectionLayer.topCurveOffset
                                        control2X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop) + fluidSelectionLayer.topSpan * 0.72
                                        control2Y: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY + fluidSelectionLayer.topCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightTop + 1
                                        y: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY + fluidSelectionLayer.rTop
                                        radiusX: fluidSelectionLayer.rTop
                                        radiusY: fluidSelectionLayer.rTop
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.rightBot + 1
                                        y: fluidSelectionLayer.drawBot + liquidShadowSource.shadowOffsetY - fluidSelectionLayer.rBot
                                        control1X: fluidSelectionLayer.rightTop + 1 - fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY1 + liquidShadowSource.shadowOffsetY
                                        control2X: fluidSelectionLayer.rightBot + 1 - fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY2 + liquidShadowSource.shadowOffsetY
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot + 1
                                        y: fluidSelectionLayer.drawBot + liquidShadowSource.shadowOffsetY
                                        radiusX: fluidSelectionLayer.rBot
                                        radiusY: fluidSelectionLayer.rBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftBot + fluidSelectionLayer.rBot - 1
                                        y: fluidSelectionLayer.drawBot + liquidShadowSource.shadowOffsetY
                                        control1X: (fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot) - fluidSelectionLayer.botSpan * 0.28
                                        control1Y: fluidSelectionLayer.drawBot + liquidShadowSource.shadowOffsetY + fluidSelectionLayer.botCurveOffset
                                        control2X: (fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot) - fluidSelectionLayer.botSpan * 0.72
                                        control2Y: fluidSelectionLayer.drawBot + liquidShadowSource.shadowOffsetY + fluidSelectionLayer.botCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftBot - 1
                                        y: fluidSelectionLayer.drawBot + liquidShadowSource.shadowOffsetY - fluidSelectionLayer.rBot
                                        radiusX: fluidSelectionLayer.rBot
                                        radiusY: fluidSelectionLayer.rBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftTop - 1
                                        y: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY + fluidSelectionLayer.rTop
                                        control1X: fluidSelectionLayer.leftBot - 1 + fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY2 + liquidShadowSource.shadowOffsetY
                                        control2X: fluidSelectionLayer.leftTop - 1 + fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY1 + liquidShadowSource.shadowOffsetY
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop - 1
                                        y: fluidSelectionLayer.drawTop + liquidShadowSource.shadowOffsetY
                                        radiusX: fluidSelectionLayer.rTop
                                        radiusY: fluidSelectionLayer.rTop
                                    }
                                }
                            }

                            MultiEffect {
                                anchors.fill: parent
                                source: liquidShadowSource
                                blurEnabled: true
                                blur: 0.56 + fluidSelectionLayer.stretchFactor * 0.16
                                blurMax: 16
                                autoPaddingEnabled: false
                                opacity: fluidSelectionLayer.hasSelection ? 0.88 : 0.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                }
                            }

                            // Layer 2: Exact morphing alpha mask & velocity-reactive optical refraction caustics
                            Shape {
                                id: liquidMask
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                visible: false
                                layer.enabled: true

                                ShapePath {
                                    fillColor: "#ffffff"
                                    strokeColor: "transparent"
                                    strokeWidth: 0

                                    startX: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop
                                    startY: fluidSelectionLayer.drawTop

                                    PathCubic {
                                        x: fluidSelectionLayer.rightTop - fluidSelectionLayer.rTop
                                        y: fluidSelectionLayer.drawTop
                                        control1X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop) + fluidSelectionLayer.topSpan * 0.28
                                        control1Y: fluidSelectionLayer.drawTop + fluidSelectionLayer.topCurveOffset
                                        control2X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop) + fluidSelectionLayer.topSpan * 0.72
                                        control2Y: fluidSelectionLayer.drawTop + fluidSelectionLayer.topCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightTop
                                        y: fluidSelectionLayer.drawTop + fluidSelectionLayer.rTop
                                        radiusX: fluidSelectionLayer.rTop
                                        radiusY: fluidSelectionLayer.rTop
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.rightBot
                                        y: fluidSelectionLayer.drawBot - fluidSelectionLayer.rBot
                                        control1X: fluidSelectionLayer.rightTop - fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY1
                                        control2X: fluidSelectionLayer.rightBot - fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY2
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot
                                        y: fluidSelectionLayer.drawBot
                                        radiusX: fluidSelectionLayer.rBot
                                        radiusY: fluidSelectionLayer.rBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftBot + fluidSelectionLayer.rBot
                                        y: fluidSelectionLayer.drawBot
                                        control1X: (fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot) - fluidSelectionLayer.botSpan * 0.28
                                        control1Y: fluidSelectionLayer.drawBot + fluidSelectionLayer.botCurveOffset
                                        control2X: (fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot) - fluidSelectionLayer.botSpan * 0.72
                                        control2Y: fluidSelectionLayer.drawBot + fluidSelectionLayer.botCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftBot
                                        y: fluidSelectionLayer.drawBot - fluidSelectionLayer.rBot
                                        radiusX: fluidSelectionLayer.rBot
                                        radiusY: fluidSelectionLayer.rBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftTop
                                        y: fluidSelectionLayer.drawTop + fluidSelectionLayer.rTop
                                        control1X: fluidSelectionLayer.leftBot + fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY2
                                        control2X: fluidSelectionLayer.leftTop + fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY1
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop
                                        y: fluidSelectionLayer.drawTop
                                        radiusX: fluidSelectionLayer.rTop
                                        radiusY: fluidSelectionLayer.rTop
                                    }
                                }
                            }

                            Item {
                                id: liquidCausticsSource
                                anchors.fill: parent
                                visible: false
                                layer.enabled: true

                                Shape {
                                    anchors.fill: parent
                                    antialiasing: true

                                    // Leading/upper cool silver lens refraction pool (shifts dynamically with flow)
                                    ShapePath {
                                        strokeWidth: 0
                                        strokeColor: "transparent"
                                        fillGradient: RadialGradient {
                                            centerX: fluidSelectionLayer.width * (0.20 + fluidSelectionLayer.stretchFactor * 0.08)
                                            centerY: fluidSelectionLayer.leadFocusY
                                            centerRadius: Math.max(120, fluidSelectionLayer.width * 0.34)
                                            focalX: centerX
                                            focalY: centerY
                                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.20 + fluidSelectionLayer.stretchFactor * 0.10) }
                                            GradientStop { position: 0.48; color: Qt.rgba(0.78, 0.89, 1.0, 0.06) }
                                            GradientStop { position: 1.0; color: "transparent" }
                                        }
                                        PathRectangle {
                                            x: 0; y: 0
                                            width: liquidCausticsSource.width
                                            height: liquidCausticsSource.height
                                        }
                                    }

                                    // Secondary cool icy-blue internal edge refraction & dispersion bounce
                                    ShapePath {
                                        strokeWidth: 0
                                        strokeColor: "transparent"
                                        fillGradient: RadialGradient {
                                            centerX: fluidSelectionLayer.width * (0.80 - fluidSelectionLayer.stretchFactor * 0.06)
                                            centerY: fluidSelectionLayer.trailFocusY
                                            centerRadius: Math.max(110, fluidSelectionLayer.width * 0.28)
                                            focalX: centerX
                                            focalY: centerY
                                            GradientStop { position: 0.0; color: Qt.rgba(0.64, 0.80, 1.0, 0.14 + fluidSelectionLayer.stretchFactor * 0.09) }
                                            GradientStop { position: 0.58; color: "transparent" }
                                        }
                                        PathRectangle {
                                            x: 0; y: 0
                                            width: liquidCausticsSource.width
                                            height: liquidCausticsSource.height
                                        }
                                    }
                                }
                            }

                            MultiEffect {
                                anchors.fill: parent
                                source: liquidCausticsSource
                                blurEnabled: true
                                blur: 0.42
                                blurMax: 16
                                autoPaddingEnabled: false
                                maskEnabled: true
                                maskSource: liquidMask
                                opacity: fluidSelectionLayer.hasSelection ? 1.0 : 0.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                }
                            }

                            // Layer 3: Native-resolution Liquid Glass lens surface, inner Fresnel rim & edge catchlights
                            Shape {
                                id: liquidShape
                                anchors.fill: parent
                                preferredRendererType: Shape.CurveRenderer
                                opacity: fluidSelectionLayer.hasSelection ? 1.0 : 0.0

                                Behavior on opacity {
                                    NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                }

                                // Primary morphing glass depth body + illuminated outer edge
                                ShapePath {
                                    fillGradient: LinearGradient {
                                        x1: fluidSelectionLayer.width * 0.5
                                        y1: fluidSelectionLayer.drawTop
                                        x2: fluidSelectionLayer.width * 0.5
                                        y2: fluidSelectionLayer.drawBot
                                        GradientStop { position: 0.0; color: Qt.rgba(1.0, 1.0, 1.0, 0.16 + fluidSelectionLayer.stretchFactor * 0.04) }
                                        GradientStop { position: 0.22; color: Qt.rgba(0.84, 0.91, 1.0, 0.08) }
                                        GradientStop { position: 0.58; color: Qt.rgba(0.68, 0.80, 0.96, 0.045) }
                                        GradientStop { position: 1.0; color: Qt.rgba(0.05, 0.08, 0.14, 0.14) }
                                    }
                                    strokeColor: Qt.rgba(0.86, 0.93, 1.0, 0.28 + fluidSelectionLayer.stretchFactor * 0.12)
                                    strokeWidth: 1
                                    capStyle: ShapePath.RoundCap
                                    joinStyle: ShapePath.RoundJoin

                                    startX: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop
                                    startY: fluidSelectionLayer.drawTop

                                    PathCubic {
                                        x: fluidSelectionLayer.rightTop - fluidSelectionLayer.rTop
                                        y: fluidSelectionLayer.drawTop
                                        control1X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop) + fluidSelectionLayer.topSpan * 0.28
                                        control1Y: fluidSelectionLayer.drawTop + fluidSelectionLayer.topCurveOffset
                                        control2X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop) + fluidSelectionLayer.topSpan * 0.72
                                        control2Y: fluidSelectionLayer.drawTop + fluidSelectionLayer.topCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightTop
                                        y: fluidSelectionLayer.drawTop + fluidSelectionLayer.rTop
                                        radiusX: fluidSelectionLayer.rTop
                                        radiusY: fluidSelectionLayer.rTop
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.rightBot
                                        y: fluidSelectionLayer.drawBot - fluidSelectionLayer.rBot
                                        control1X: fluidSelectionLayer.rightTop - fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY1
                                        control2X: fluidSelectionLayer.rightBot - fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY2
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot
                                        y: fluidSelectionLayer.drawBot
                                        radiusX: fluidSelectionLayer.rBot
                                        radiusY: fluidSelectionLayer.rBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftBot + fluidSelectionLayer.rBot
                                        y: fluidSelectionLayer.drawBot
                                        control1X: (fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot) - fluidSelectionLayer.botSpan * 0.28
                                        control1Y: fluidSelectionLayer.drawBot + fluidSelectionLayer.botCurveOffset
                                        control2X: (fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot) - fluidSelectionLayer.botSpan * 0.72
                                        control2Y: fluidSelectionLayer.drawBot + fluidSelectionLayer.botCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftBot
                                        y: fluidSelectionLayer.drawBot - fluidSelectionLayer.rBot
                                        radiusX: fluidSelectionLayer.rBot
                                        radiusY: fluidSelectionLayer.rBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftTop
                                        y: fluidSelectionLayer.drawTop + fluidSelectionLayer.rTop
                                        control1X: fluidSelectionLayer.leftBot + fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY2
                                        control2X: fluidSelectionLayer.leftTop + fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY1
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop
                                        y: fluidSelectionLayer.drawTop
                                        radiusX: fluidSelectionLayer.rTop
                                        radiusY: fluidSelectionLayer.rTop
                                    }
                                }

                                // Inset Fresnel inner reflection rim tracing the morphing contour
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Qt.rgba(1, 1, 1, 0.11 + fluidSelectionLayer.stretchFactor * 0.04)
                                    strokeWidth: 1
                                    capStyle: ShapePath.RoundCap
                                    joinStyle: ShapePath.RoundJoin

                                    startX: fluidSelectionLayer.leftTop + 1 + fluidSelectionLayer.irTop
                                    startY: fluidSelectionLayer.drawTop + 1

                                    PathCubic {
                                        x: fluidSelectionLayer.rightTop - 1 - fluidSelectionLayer.irTop
                                        y: fluidSelectionLayer.drawTop + 1
                                        control1X: (fluidSelectionLayer.leftTop + 1 + fluidSelectionLayer.irTop) + Math.max(0, fluidSelectionLayer.topSpan - 2) * 0.28
                                        control1Y: fluidSelectionLayer.drawTop + 1 + fluidSelectionLayer.topCurveOffset
                                        control2X: (fluidSelectionLayer.leftTop + 1 + fluidSelectionLayer.irTop) + Math.max(0, fluidSelectionLayer.topSpan - 2) * 0.72
                                        control2Y: fluidSelectionLayer.drawTop + 1 + fluidSelectionLayer.topCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightTop - 1
                                        y: fluidSelectionLayer.drawTop + 1 + fluidSelectionLayer.irTop
                                        radiusX: fluidSelectionLayer.irTop
                                        radiusY: fluidSelectionLayer.irTop
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.rightBot - 1
                                        y: fluidSelectionLayer.drawBot - 1 - fluidSelectionLayer.irBot
                                        control1X: fluidSelectionLayer.rightTop - 1 - fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY1
                                        control2X: fluidSelectionLayer.rightBot - 1 - fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY2
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.rightBot - 1 - fluidSelectionLayer.irBot
                                        y: fluidSelectionLayer.drawBot - 1
                                        radiusX: fluidSelectionLayer.irBot
                                        radiusY: fluidSelectionLayer.irBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftBot + 1 + fluidSelectionLayer.irBot
                                        y: fluidSelectionLayer.drawBot - 1
                                        control1X: (fluidSelectionLayer.rightBot - 1 - fluidSelectionLayer.irBot) - Math.max(0, fluidSelectionLayer.botSpan - 2) * 0.28
                                        control1Y: fluidSelectionLayer.drawBot - 1 + fluidSelectionLayer.botCurveOffset
                                        control2X: (fluidSelectionLayer.rightBot - 1 - fluidSelectionLayer.irBot) - Math.max(0, fluidSelectionLayer.botSpan - 2) * 0.72
                                        control2Y: fluidSelectionLayer.drawBot - 1 + fluidSelectionLayer.botCurveOffset
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftBot + 1
                                        y: fluidSelectionLayer.drawBot - 1 - fluidSelectionLayer.irBot
                                        radiusX: fluidSelectionLayer.irBot
                                        radiusY: fluidSelectionLayer.irBot
                                    }
                                    PathCubic {
                                        x: fluidSelectionLayer.leftTop + 1
                                        y: fluidSelectionLayer.drawTop + 1 + fluidSelectionLayer.irTop
                                        control1X: fluidSelectionLayer.leftBot + 1 + fluidSelectionLayer.waistPinch
                                        control1Y: fluidSelectionLayer.ctrlY2
                                        control2X: fluidSelectionLayer.leftTop + 1 + fluidSelectionLayer.waistPinch
                                        control2Y: fluidSelectionLayer.ctrlY1
                                    }
                                    PathArc {
                                        x: fluidSelectionLayer.leftTop + 1 + fluidSelectionLayer.irTop
                                        y: fluidSelectionLayer.drawTop + 1
                                        radiusX: fluidSelectionLayer.irTop
                                        radiusY: fluidSelectionLayer.irTop
                                    }
                                }

                                // Crisp top glass meniscus specular catchlight
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Qt.rgba(1, 1, 1, 0.46 + fluidSelectionLayer.stretchFactor * 0.16)
                                    strokeWidth: 1.25
                                    capStyle: ShapePath.RoundCap

                                    startX: fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop + 4
                                    startY: fluidSelectionLayer.drawTop + 1

                                    PathCubic {
                                        x: fluidSelectionLayer.rightTop - fluidSelectionLayer.rTop - 4
                                        y: fluidSelectionLayer.drawTop + 1
                                        control1X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop + 4) + Math.max(0, fluidSelectionLayer.topSpan - 8) * 0.28
                                        control1Y: fluidSelectionLayer.drawTop + 1 + fluidSelectionLayer.topCurveOffset
                                        control2X: (fluidSelectionLayer.leftTop + fluidSelectionLayer.rTop + 4) + Math.max(0, fluidSelectionLayer.topSpan - 8) * 0.72
                                        control2Y: fluidSelectionLayer.drawTop + 1 + fluidSelectionLayer.topCurveOffset
                                    }
                                }

                                // Subtle bottom glass bounce reflection
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: Qt.rgba(0.76, 0.88, 1.0, 0.22 + fluidSelectionLayer.stretchFactor * 0.10)
                                    strokeWidth: 1
                                    capStyle: ShapePath.RoundCap

                                    startX: fluidSelectionLayer.leftBot + fluidSelectionLayer.rBot + 8
                                    startY: fluidSelectionLayer.drawBot - 1

                                    PathCubic {
                                        x: fluidSelectionLayer.rightBot - fluidSelectionLayer.rBot - 8
                                        y: fluidSelectionLayer.drawBot - 1
                                        control1X: (fluidSelectionLayer.leftBot + fluidSelectionLayer.rBot + 8) + Math.max(0, fluidSelectionLayer.botSpan - 16) * 0.28
                                        control1Y: fluidSelectionLayer.drawBot - 1 + fluidSelectionLayer.botCurveOffset
                                        control2X: (fluidSelectionLayer.leftBot + fluidSelectionLayer.rBot + 8) + Math.max(0, fluidSelectionLayer.botSpan - 16) * 0.72
                                        control2Y: fluidSelectionLayer.drawBot - 1 + fluidSelectionLayer.botCurveOffset
                                    }
                                }

                                // Curved left architectural selection indicator bending along the morphing left contour
                                ShapePath {
                                    fillColor: "transparent"
                                    strokeColor: "#9fc4ff"
                                    strokeWidth: 2
                                    capStyle: ShapePath.RoundCap

                                    startX: fluidSelectionLayer.leftTop + 2
                                    startY: fluidSelectionLayer.drawTop + fluidSelectionLayer.rTop + 2

                                    PathCubic {
                                        x: fluidSelectionLayer.leftBot + 2
                                        y: fluidSelectionLayer.drawBot - fluidSelectionLayer.rBot - 2
                                        control1X: fluidSelectionLayer.leftTop + fluidSelectionLayer.waistPinch + 2
                                        control1Y: fluidSelectionLayer.ctrlY1
                                        control2X: fluidSelectionLayer.leftBot + fluidSelectionLayer.waistPinch + 2
                                        control2Y: fluidSelectionLayer.ctrlY2
                                    }
                                }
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
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                anchors.topMargin: 1
                                anchors.bottomMargin: 1
                                radius: 10
                                color: (!rowItem.isSelected && rowItem.hovered)
                                    ? Qt.rgba(1, 1, 1, 0.04)
                                    : "transparent"

                                Behavior on color {
                                    ColorAnimation { duration: 85; easing.type: Easing.OutQuad }
                                }
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 22
                                anchors.rightMargin: 22
                                spacing: 12

                                // Small crisp icon inside quiet icon well (subtly magnified when floating glass arrives)
                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: 7
                                    color: rowItem.isSelected ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                                    scale: rowItem.isSelected ? 1.05 : 1.0

                                    Behavior on color {
                                        ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                                    }
                                    Behavior on scale {
                                        NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
                                    }

                                    Image {
                                        id: appIcon
                                        anchors.centerIn: parent
                                        width: 20
                                        height: 20
                                        source: rowItem.resolvedIcon
                                        sourceSize.width: 20
                                        sourceSize.height: 20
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
                                        font.pixelSize: 15

                                        Behavior on color {
                                            ColorAnimation { duration: 90; easing.type: Easing.OutCubic }
                                        }
                                    }
                                }

                                // Two-tier editorial typography (auto-centered when description is absent)
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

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

                                Text {
                                    Layout.alignment: Qt.AlignVCenter
                                    text: "⏎"
                                    color: "#9fc4ff"
                                    font.family: launcherWindow.motion.monoFamily
                                    font.pixelSize: 11
                                    opacity: rowItem.isSelected ? 0.92 : 0.0

                                    Behavior on opacity {
                                        NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
                                    }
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

                // Hairline separator
                Rectangle {
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.preferredHeight: 1
                    color: Qt.rgba(1, 1, 1, 0.07)
                }

                // 4. Minimal Editorial Footer
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: launcherWindow.footerHeight

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 20
                        anchors.rightMargin: 20
                        spacing: 14

                        Text {
                            text: "↑↓ / ^J ^K  Navigate"
                            color: "#727a88"
                            font.family: launcherWindow.motion.fontFamily
                            font.pixelSize: 11
                        }

                        Text {
                            text: "·"
                            color: "#525864"
                            font.pixelSize: 11
                        }

                        Text {
                            text: "⏎  Launch"
                            color: "#727a88"
                            font.family: launcherWindow.motion.fontFamily
                            font.pixelSize: 11
                        }

                        Item { Layout.fillWidth: true }

                        Text {
                            text: "Esc  Close"
                            color: "#727a88"
                            font.family: launcherWindow.motion.fontFamily
                            font.pixelSize: 11
                        }
                    }
                }
            }
        }
    }
}
