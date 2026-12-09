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
    readonly property int itemGap: 6
    readonly property real compactContentWidth: leftCore.implicitWidth + itemGap + clockBtn.implicitWidth + itemGap + rightCore.implicitWidth
    readonly property int compactWidth: Math.max(412, Math.ceil(compactContentWidth) + horizontalPad * 2)
    readonly property real compactStartX: (compactWidth - compactContentWidth) / 2

    readonly property real expandSpan: Math.max(1, waybarTargetWidth - compactWidth)
    readonly property real morphProgress: Math.max(0, Math.min(1, (width - compactWidth) / expandSpan))
    readonly property real waybarReveal: Math.max(0, Math.min(1, (morphProgress - 0.22) / 0.58))

    readonly property real leftCompactX: compactStartX
    readonly property real leftWaybarX: horizontalPad
    readonly property real centerCompactX: compactStartX + leftCore.implicitWidth + itemGap
    readonly property real centerWaybarX: (width - clockBtn.implicitWidth) / 2
    readonly property real rightCompactX: centerCompactX + clockBtn.implicitWidth + itemGap
    readonly property real rightWaybarX: width - horizontalPad - rightCore.implicitWidth

    readonly property bool hasVisibleIndicators: root.system.hasMic
        || root.system.hasBacklight
        || root.system.hasDnd
        || root.system.hasNightLight
        || root.system.hasPowerProfiles

    // Hyprland workspaces state for Waybar mode
    readonly property var hyprMonitor: root.monitorScreen
        ? Hyprland.monitorFor(root.monitorScreen)
        : Hyprland.focusedMonitor
    readonly property int activeWorkspaceId: (hyprMonitor && hyprMonitor.activeWorkspace)
        ? hyprMonitor.activeWorkspace.id
        : (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1)
    property int workspaceRev: 0

    readonly property var workspaceList: {
        const _rev = root.workspaceRev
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

        const list = []
        for (let j = 0; j < ids.length; j++) {
            const id = ids[j]
            const wsObj = byId[id] || null
            const count = wsObj && wsObj.toplevels && wsObj.toplevels.values
                ? wsObj.toplevels.values.length
                : 0
            list.push({
                id: id,
                active: id === activeId,
                occupied: count > 0
            })
        }
        return list
    }

    function stepWorkspace(delta) {
        const list = root.workspaceList
        if (!list || list.length === 0) return
        let idx = 0
        for (let i = 0; i < list.length; i++) {
            if (list[i].active) {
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
                root.workspaceRev++
            }
        }
    }

    implicitWidth: waybarMode ? waybarTargetWidth : compactWidth
    implicitHeight: root.motion.pillHeight

    // Left core: Application launcher emblem + hairline divider
    RowLayout {
        id: leftCore
        anchors.verticalCenter: parent.verticalCenter
        x: root.leftCompactX + (root.leftWaybarX - root.leftCompactX) * root.morphProgress
        spacing: root.itemGap

        // Application launcher button (Spider-Man vector emblem, neutral frosted white)
        Rectangle {
            id: launcherBtn
            readonly property bool hovered: launcherMouse.containsMouse
            readonly property bool pressed: launcherMouse.pressed

            Layout.preferredWidth: 28
            Layout.preferredHeight: 22
            Layout.alignment: Qt.AlignVCenter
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

        // Crisp hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            Layout.alignment: Qt.AlignVCenter
            color: root.theme.glassBorder
        }
    }

    // Waybar Left Section: Hyprland workspaces (fades in smoothly after horizontal expansion)
    Item {
        id: workspacesContainer
        readonly property real availableSpace: Math.max(0, clockBtn.x - x - root.itemGap)

        anchors.verticalCenter: parent.verticalCenter
        x: leftCore.x + leftCore.implicitWidth + root.itemGap
        width: Math.min(workspacesRow.implicitWidth, availableSpace)
        height: 22
        clip: true
        visible: opacity > 0.01
        opacity: availableSpace >= 22 ? root.waybarReveal : 0
        enabled: root.waybarMode && root.morphProgress > 0.5

        RowLayout {
            id: workspacesRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3

            Repeater {
                model: root.workspaceList

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool hovered: wsMouse.containsMouse
                    readonly property bool pressed: wsMouse.pressed

                    Layout.preferredWidth: modelData.id >= 10 ? 26 : 22
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignVCenter
                    radius: 11
                    color: modelData.active
                        ? root.theme.glassTileHover
                        : (pressed
                            ? root.theme.glassTilePressed
                            : (hovered ? root.theme.glassHighlight : "transparent"))
                    border.width: 1
                    border.color: modelData.active
                        ? root.theme.glassRimBright
                        : (hovered ? root.theme.glassBorder : "transparent")

                    Behavior on color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }
                    Behavior on border.color {
                        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: String(modelData.id)
                        color: modelData.active
                            ? root.theme.textPrimary
                            : (hovered
                                ? "#ffffff"
                                : (modelData.occupied ? root.theme.textSecondary : root.theme.outline))
                        font.family: root.motion.monoFamily
                        font.pixelSize: 11
                        font.weight: modelData.active
                            ? Font.DemiBold
                            : (modelData.occupied ? Font.Medium : Font.Normal)
                        verticalAlignment: Text.AlignVCenter
                        horizontalAlignment: Text.AlignHCenter

                        Behavior on color {
                            ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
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

    // Center: Clock & shortened date (opens Control Center)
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

    // Waybar Right Indicators: Mic, DND, Night Light, Power Mode, Backlight (only available hardware/services)
    Item {
        id: indicatorsContainer
        readonly property real availableSpace: Math.max(
            0,
            rightCore.x - (clockBtn.x + clockBtn.implicitWidth + root.itemGap) - root.itemGap
        )

        anchors.verticalCenter: parent.verticalCenter
        x: rightCore.x - width - root.itemGap
        width: Math.min(indicatorsRow.implicitWidth, availableSpace)
        height: 22
        clip: true
        visible: opacity > 0.01 && root.hasVisibleIndicators
        opacity: availableSpace >= 22 ? root.waybarReveal : 0
        enabled: root.waybarMode && root.morphProgress > 0.5

        RowLayout {
            id: indicatorsRow
            anchors.verticalCenter: parent.verticalCenter
            spacing: root.itemGap

            PillButton {
                visible: root.system.hasMic
                Layout.alignment: Qt.AlignVCenter
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: root.system.micIcon
                accentColor: root.system.micMuted ? root.theme.outline : root.theme.textSecondary
                horizontalPadding: 6
                verticalPadding: 3
                iconSize: 13
                onClicked: root.system.toggleMicMute()
            }

            PillButton {
                visible: root.system.hasDnd
                Layout.alignment: Qt.AlignVCenter
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: root.system.dndEnabled ? "󰂛" : "󰂚"
                accentColor: root.system.dndEnabled ? root.theme.warning : root.theme.textSecondary
                horizontalPadding: 6
                verticalPadding: 3
                iconSize: 13
                active: root.system.dndEnabled
                onClicked: root.system.toggleDnd()
                onSecondaryClicked: root.system.runDetached(["swaync-client", "-t"])
            }

            PillButton {
                visible: root.system.hasNightLight
                Layout.alignment: Qt.AlignVCenter
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: "󰖔"
                accentColor: root.system.nightLightEnabled ? root.theme.warning : root.theme.textSecondary
                horizontalPadding: 6
                verticalPadding: 3
                iconSize: 13
                active: root.system.nightLightEnabled
                onClicked: root.system.toggleNightLight()
            }

            PillButton {
                visible: root.system.hasPowerProfiles
                Layout.alignment: Qt.AlignVCenter
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: root.system.powerProfileIcon
                accentColor: root.system.powerProfileLabel === "Performance"
                    ? root.theme.primary
                    : (root.system.powerProfileLabel === "Saver" ? root.theme.success : root.theme.textSecondary)
                horizontalPadding: 6
                verticalPadding: 3
                iconSize: 13
                active: root.system.powerProfileLabel === "Performance"
                onClicked: root.system.cyclePowerProfile()
                onSecondaryClicked: root.togglePanel("battery")
            }

            PillButton {
                visible: root.system.hasBacklight
                Layout.alignment: Qt.AlignVCenter
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: "󰃟"
                label: root.system.brightnessPercent + "%"
                labelFontFamily: root.motion.monoFamily
                labelFixedWidth: root.fixedBatLabelWidth
                accentColor: root.theme.textPrimary
                horizontalPadding: 7
                verticalPadding: 3
                iconSize: 13
                labelSize: 11
                active: root.activePanel === "settings"
                onClicked: root.togglePanel("settings")
                onWheelScrolled: function(deltaY) {
                    root.system.setBrightness(root.system.brightnessPercent + (deltaY > 0 ? 5 : -5))
                }
            }
        }
    }

    // Right core: Divider + Volume, Wi-Fi, Bluetooth, Battery
    RowLayout {
        id: rightCore
        anchors.verticalCenter: parent.verticalCenter
        x: root.rightCompactX + (root.rightWaybarX - root.rightCompactX) * root.morphProgress
        spacing: root.itemGap

        // Crisp hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            Layout.alignment: Qt.AlignVCenter
            color: root.theme.glassBorder
            opacity: root.hasVisibleIndicators ? 1 : (1 - root.morphProgress)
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
