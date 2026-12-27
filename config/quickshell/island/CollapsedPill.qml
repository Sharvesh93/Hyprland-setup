import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import "../components"

// Top-edge attached persistent Liquid Glass status bar.
// Morphs smoothly between the compact Dynamic Island pill (waybarMode: false)
// and an Omarchy-inspired horizontal Waybar layout (waybarMode: true) without
// resizing vertically or recreating status modules.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property string activePanel: ""
    property bool waybarMode: false
    property int waybarTargetWidth: 960
    property var monitorScreen: null

    signal togglePanel(string panelId)

    TextMetrics {
        id: volWidth100
        font.family: root.motion.monoFamily
        font.pixelSize: 11
        text: "100%"
    }

    TextMetrics {
        id: volWidthMute
        font.family: root.motion.monoFamily
        font.pixelSize: 11
        text: "Mute"
    }

    TextMetrics {
        id: batWidth100
        font.family: root.motion.monoFamily
        font.pixelSize: 11
        text: "100%"
    }

    readonly property int fixedVolLabelWidth: Math.ceil(Math.max(volWidth100.width, volWidthMute.width))
    readonly property int fixedBatLabelWidth: Math.ceil(batWidth100.width)

    readonly property int horizontalPad: 17
    readonly property int waybarPad: 12
    readonly property int itemGap: 6
    readonly property real compactLeftWidth: launcherBtn.width + itemGap + leftDivider.width
    readonly property real compactContentWidth: compactLeftWidth + itemGap + clockBtn.implicitWidth + itemGap + rightCore.implicitWidth
    readonly property int compactWidth: Math.max(412, Math.ceil(compactContentWidth) + horizontalPad * 2)
    readonly property real compactStartX: (compactWidth - compactContentWidth) / 2

    readonly property real expandSpan: Math.max(1, waybarTargetWidth - compactWidth)
    readonly property real morphProgress: Math.max(0, Math.min(1, (width - compactWidth) / expandSpan))
    readonly property real waybarReveal: Math.max(0, Math.min(1, (morphProgress - 0.22) / 0.58))

    readonly property real launcherCompactX: compactStartX
    readonly property real launcherWaybarX: (width - launcherBtn.width) / 2
    readonly property real rightCompactX: centerCompactX + clockBtn.implicitWidth + itemGap
    readonly property real rightWaybarX: width - waybarPad - rightCore.implicitWidth
    readonly property real centerCompactX: compactStartX + compactLeftWidth + itemGap
    readonly property real centerWaybarX: rightWaybarX - itemGap - clockBtn.implicitWidth

    // Hyprland workspaces state for full-width status bar mode
    readonly property var hyprMonitor: root.monitorScreen
        ? Hyprland.monitorFor(root.monitorScreen)
        : Hyprland.focusedMonitor
    readonly property int activeWorkspaceId: (hyprMonitor && hyprMonitor.activeWorkspace)
        ? hyprMonitor.activeWorkspace.id
        : (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1)
    property var workspaceList: [
        { id: 1, occupied: false },
        { id: 2, occupied: false },
        { id: 3, occupied: false },
        { id: 4, occupied: false },
        { id: 5, occupied: false }
    ]

    function rebuildWorkspaceList() {
        const activeId = root.activeWorkspaceId
        const raw = Hyprland.workspaces ? Hyprland.workspaces.values : []
        const byId = {}
        const ids = [1, 2, 3, 4, 5]

        for (let i = 0; i < raw.length; i++) {
            const ws = raw[i]
            if (!ws || ws.id <= 0) continue
            byId[ws.id] = ws
            if (ids.indexOf(ws.id) === -1) {
                ids.push(ws.id)
            }
        }
        if (activeId > 0 && ids.indexOf(activeId) === -1) {
            ids.push(activeId)
        }
        ids.sort(function(a, b) { return a - b })

        const next = []
        for (let j = 0; j < ids.length; j++) {
            const id = ids[j]
            const wsObj = byId[id] || null
            const count = wsObj && wsObj.toplevels && wsObj.toplevels.values
                ? wsObj.toplevels.values.length
                : 0
            next.push({
                id: id,
                occupied: count > 0
            })
        }

        // Only replace the array when IDs or occupancy change so delegates keep smooth transitions.
        let changed = next.length !== root.workspaceList.length
        if (!changed) {
            for (let k = 0; k < next.length; k++) {
                if (next[k].id !== root.workspaceList[k].id || next[k].occupied !== root.workspaceList[k].occupied) {
                    changed = true
                    break
                }
            }
        }
        if (changed) {
            root.workspaceList = next
        }
    }

    readonly property var activeWorkspaceGeom: {
        const spacing = 3
        let cursorX = 0
        for (let i = 0; i < root.workspaceList.length; i++) {
            const ws = root.workspaceList[i]
            const w = ws.id >= 10 ? 26 : 22
            if (ws.id === root.activeWorkspaceId) {
                return { found: true, x: cursorX, width: w }
            }
            cursorX += w + spacing
        }
        return { found: false, x: 0, width: 22 }
    }

    onActiveWorkspaceIdChanged: root.rebuildWorkspaceList()

    Component.onCompleted: root.rebuildWorkspaceList()

    function stepWorkspace(delta) {
        const list = root.workspaceList
        if (!list || list.length === 0) return
        let idx = 0
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === root.activeWorkspaceId) {
                idx = i
                break
            }
        }
        const nextIdx = Math.max(0, Math.min(list.length - 1, idx + delta))
        if (nextIdx !== idx) {
            Hyprland.dispatch("workspace " + list[nextIdx].id)
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const name = event ? String(event.name) : ""
            if (name === "workspacev2" || name === "focusedmonv2" || name === "moveworkspacev2"
                    || name === "createworkspacev2" || name === "destroyworkspacev2"
                    || name === "openwindow" || name === "closewindow" || name === "movewindowv2") {
                Hyprland.refreshMonitors()
                Hyprland.refreshWorkspaces()
                root.rebuildWorkspaceList()
            }
        }
    }

    implicitWidth: waybarMode ? waybarTargetWidth : compactWidth
    implicitHeight: root.motion.pillHeight

    // Spider-Man vector emblem: left side in Dynamic Island mode, screen-centered in full-width bar mode
    Rectangle {
        id: launcherBtn
        readonly property bool hovered: launcherMouse.containsMouse
        readonly property bool pressed: launcherMouse.pressed

        anchors.verticalCenter: parent.verticalCenter
        x: root.launcherCompactX + (root.launcherWaybarX - root.launcherCompactX) * root.morphProgress
        width: 28
        height: 22
        radius: 11
        color: pressed
            ? root.theme.glassTilePressed
            : (hovered ? root.theme.glassHighlight : "transparent")
        border.width: 1
        border.color: hovered ? root.theme.glassBorder : "transparent"
        clip: true

        Behavior on color {
            ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
        }
        Behavior on border.color {
            ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
        }

        SpiderEmblem {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: launcherBtn.hovered && !launcherBtn.pressed ? -0.5 : 0
            size: 14
            color: launcherBtn.hovered ? "#ffffff" : root.theme.textPrimary

            Behavior on anchors.verticalCenterOffset {
                NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
            }
            Behavior on color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }
        }

        MouseArea {
            id: launcherMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.system.launchAppMenu()
        }
    }

    // Crisp hairline divider (visible in Dynamic Island mode; fades out when spider moves to center)
    Rectangle {
        id: leftDivider
        anchors.verticalCenter: parent.verticalCenter
        x: launcherBtn.x + launcherBtn.width + root.itemGap
        width: 1
        height: 12
        color: root.theme.glassBorder
        opacity: 1 - root.morphProgress
        visible: opacity > 0.01
    }

    // Full-width bar Left Section: Hyprland workspaces with smooth sliding active indicator
    Item {
        id: workspacesContainer
        readonly property real availableSpace: Math.max(0, launcherBtn.x - x - root.itemGap)
        property bool indicatorReady: false

        function syncIndicator(instant) {
            const geom = root.activeWorkspaceGeom
            if (!geom.found) {
                wsActiveIndicator.visible = false
                return
            }
            if (instant || !indicatorReady || !workspacesContainer.visible) {
                wsActiveIndicator.animateMove = false
                wsActiveIndicator.x = geom.x
                wsActiveIndicator.width = geom.width
                wsActiveIndicator.visible = true
                wsActiveIndicator.animateMove = true
                if (workspacesContainer.visible) {
                    indicatorReady = true
                }
            } else {
                wsActiveIndicator.x = geom.x
                wsActiveIndicator.width = geom.width
                wsActiveIndicator.visible = true
            }
        }

        anchors.verticalCenter: parent.verticalCenter
        x: root.waybarPad
        width: Math.min(wsTrack.implicitWidth, availableSpace)
        height: 22
        clip: true
        visible: opacity > 0.01
        opacity: availableSpace >= 22 ? root.waybarReveal : 0
        enabled: root.waybarMode && root.morphProgress > 0.5

        onVisibleChanged: {
            if (visible) {
                syncIndicator(true)
            } else {
                indicatorReady = false
            }
        }

        Connections {
            target: root
            function onActiveWorkspaceGeomChanged() {
                workspacesContainer.syncIndicator(false)
            }
        }

        Item {
            id: wsTrack
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: workspacesRow.implicitWidth
            implicitHeight: 22
            width: implicitWidth
            height: implicitHeight

            // Smooth sliding selection indicator for the active workspace (expanded bar mode only)
            Rectangle {
                id: wsActiveIndicator
                property bool animateMove: false
                y: 0
                height: 22
                radius: 5
                visible: false
                color: root.theme.glassTileHover
                border.width: 1
                border.color: root.theme.glassRimBright

                Behavior on x {
                    enabled: wsActiveIndicator.animateMove
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }
                Behavior on width {
                    enabled: wsActiveIndicator.animateMove
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutCubic
                    }
                }

                // Crisp bottom accent bar marking the active workspace
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(8, parent.width - 10)
                    height: 1.5
                    radius: 1
                    color: root.theme.textPrimary
                    opacity: 0.9
                }
            }

            RowLayout {
                id: workspacesRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3

                Repeater {
                    model: root.workspaceList

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isActive: modelData.id === root.activeWorkspaceId
                        readonly property bool hovered: wsMouse.containsMouse
                        readonly property bool pressed: wsMouse.pressed

                        Layout.preferredWidth: modelData.id >= 10 ? 26 : 22
                        Layout.preferredHeight: 22
                        Layout.alignment: Qt.AlignVCenter
                        radius: 5
                        color: pressed
                            ? root.theme.glassTilePressed
                            : (hovered && !isActive ? root.theme.glassHighlight : "transparent")
                        border.width: 1
                        border.color: hovered && !isActive ? root.theme.glassBorder : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                        }
                        Behavior on border.color {
                            ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                        }

                        Text {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: isActive ? -0.5 : 0
                            text: String(modelData.id)
                            color: isActive
                                ? "#ffffff"
                                : (hovered
                                    ? root.theme.textPrimary
                                    : (modelData.occupied ? root.theme.textSecondary : root.theme.outline))
                            opacity: isActive || modelData.occupied || hovered ? 1 : 0.72
                            font.family: root.motion.monoFamily
                            font.pixelSize: 11
                            font.weight: isActive
                                ? Font.DemiBold
                                : (modelData.occupied ? Font.Medium : Font.Normal)
                            verticalAlignment: Text.AlignVCenter
                            horizontalAlignment: Text.AlignHCenter

                            Behavior on color {
                                ColorAnimation { duration: 150; easing.type: Easing.OutCubic }
                            }
                            Behavior on opacity {
                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                            }
                            Behavior on anchors.verticalCenterOffset {
                                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
                            }
                        }

                        // Subtle marker dot for occupied inactive workspaces
                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 2.5
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 3
                            height: 2
                            radius: 1
                            color: root.theme.textSecondary
                            opacity: (!isActive && modelData.occupied) ? 0.65 : 0

                            Behavior on opacity {
                                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                            }
                        }

                        MouseArea {
                            id: wsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Hyprland.dispatch("workspace " + modelData.id)
                            onWheel: function(wheel) {
                                root.stepWorkspace(wheel.angleDelta.y > 0 ? -1 : 1)
                            }
                        }
                    }
                }
            }
        }
    }

    // Clock & shortened date (center in Dynamic Island mode; right section in full-width bar mode)
    PillButton {
        id: clockBtn
        anchors.verticalCenter: parent.verticalCenter
        x: root.centerCompactX + (root.centerWaybarX - root.centerCompactX) * root.morphProgress
        theme: root.theme
        motion: root.motion
        neutralChrome: true
        label: root.system.timeText + "  ·  " + root.system.dateShort
        labelSize: 12
        horizontalPadding: 9
        verticalPadding: 3
        active: root.activePanel === "settings"
        onClicked: root.togglePanel("settings")
    }

    // Right core: Divider + Volume, Wi-Fi, Bluetooth, Battery
    RowLayout {
        id: rightCore
        anchors.verticalCenter: parent.verticalCenter
        x: root.rightCompactX + (root.rightWaybarX - root.rightCompactX) * root.morphProgress
        spacing: root.itemGap

        // Crisp hairline divider separating clock from essential system indicators
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            Layout.alignment: Qt.AlignVCenter
            color: root.theme.glassBorder
        }

        // Volume level & mute state (fixed-width label prevents pill jitter; wheel adjusts, right-click mutes)
        PillButton {
            id: volumeBtn
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            neutralChrome: true
            icon: root.system.hasAudioSink ? root.system.volumeIcon : "󰖁"
            label: !root.system.hasAudioSink
                ? "--"
                : (root.system.muted ? "Mute" : (root.system.volumePercent + "%"))
            labelFontFamily: root.motion.monoFamily
            labelFixedWidth: root.fixedVolLabelWidth
            accentColor: (!root.system.hasAudioSink || root.system.muted)
                ? root.theme.outline
                : root.theme.textPrimary
            horizontalPadding: 7
            verticalPadding: 3
            iconSize: 13
            labelSize: 11
            active: root.activePanel === "settings"
            onClicked: root.togglePanel("settings")
            onSecondaryClicked: root.system.toggleMute()
            onWheelScrolled: function(deltaY) {
                root.system.adjustVolume(deltaY > 0 ? 5 : -5)
            }
        }

        // Wi-Fi status
        PillButton {
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            neutralChrome: true
            icon: root.system.wifiIcon
            accentColor: root.system.wifiEnabled
                ? (root.system.wifiSsid ? root.theme.textPrimary : root.theme.textSecondary)
                : root.theme.outline
            horizontalPadding: 7
            verticalPadding: 3
            iconSize: 13
            active: root.activePanel === "wifi"
            onClicked: root.togglePanel("wifi")
        }

        // Bluetooth status
        PillButton {
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            neutralChrome: true
            icon: root.system.btIcon
            accentColor: root.system.btEnabled
                ? (root.system.btConnectedCount > 0 ? root.theme.textPrimary : root.theme.textSecondary)
                : root.theme.outline
            horizontalPadding: 7
            verticalPadding: 3
            iconSize: 13
            active: root.activePanel === "bluetooth"
            onClicked: root.togglePanel("bluetooth")
        }

        // Battery status: Normal / Charging / Fully Charged / Low / Critical
        PillButton {
            id: batteryBtn
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            neutralChrome: true
            icon: root.system.batteryIcon
            label: root.system.hasBattery ? (root.system.batteryPercent + "%") : "AC"
            labelFontFamily: root.motion.monoFamily
            labelFixedWidth: root.fixedBatLabelWidth
            accentColor: {
                if (root.system.batteryCritical) return root.theme.critical
                if (root.system.batteryLow) return root.theme.warning
                if (root.system.batteryCharging) return root.theme.success
                if (root.system.batteryFullyCharged || root.system.batteryThreshold) return root.theme.batteryFull
                return root.theme.textPrimary
            }
            customBg: root.system.batteryCritical ? "#2e1619" : "transparent"
            customBorder: root.system.batteryCritical ? "#7a2f35" : "transparent"
            horizontalPadding: 8
            verticalPadding: 3
            iconSize: 13
            labelSize: 11
            active: root.activePanel === "battery"
            onClicked: root.togglePanel("battery")
        }
    }
}
