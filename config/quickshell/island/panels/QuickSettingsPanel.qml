import QtQuick
import QtQuick.Layouts
import "../../components"

// Quick Settings panel inside the Dynamic Island.
// Shows only controls backed by working hardware/services on the system.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property bool active: false

    signal switchTab(string tabId)
    signal dismiss()

    readonly property int toggleCount:
        (system.wifiAvailable ? 1 : 0) +
        (system.btAvailable ? 1 : 0) +
        (system.hasDnd ? 1 : 0) +
        (system.hasNightLight ? 1 : 0) +
        (system.hasPowerProfiles ? 1 : 0)
    readonly property int toggleRows: Math.ceil(toggleCount / 2)

    readonly property int preferredWidth: 404
    readonly property int preferredHeight: {
        let h = 42 // action bar + spacing
        if (system.hasAudioSink) h += 50
        if (system.hasMic) h += 50
        if (system.hasBacklight) h += 50
        if (toggleRows > 0) h += toggleRows * 62
        return Math.max(180, h)
    }

    onActiveChanged: {
        if (active) {
            system.refreshWifi(false)
            system.refreshBrightness()
            system.refreshToggles()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        SliderRow {
            visible: root.system.hasAudioSink
            Layout.fillWidth: true
            theme: root.theme
            motion: root.motion
            icon: root.system.volumeIcon
            value: root.system.volumePercent
            muted: root.system.muted
            onIconClicked: root.system.toggleMute()
            onValueEdited: function(v) { root.system.setVolume(v) }
        }

        SliderRow {
            visible: root.system.hasMic
            Layout.fillWidth: true
            theme: root.theme
            motion: root.motion
            icon: root.system.micIcon
            value: root.system.micPercent
            muted: root.system.micMuted
            onIconClicked: root.system.toggleMicMute()
            onValueEdited: function(v) { root.system.setMicVolume(v) }
        }

        SliderRow {
            visible: root.system.hasBacklight
            Layout.fillWidth: true
            theme: root.theme
            motion: root.motion
            icon: "󰃟"
            value: root.system.brightnessPercent
            minValue: 5
            onValueEdited: function(v) { root.system.setBrightness(v) }
        }

        GridLayout {
            visible: root.toggleCount > 0
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            ToggleTile {
                visible: root.system.wifiAvailable
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: root.system.wifiIcon
                label: "Wi-Fi"
                subtitle: root.system.wifiEnabled
                    ? (root.system.wifiSsid || "Disconnected")
                    : "Off"
                active: root.system.wifiEnabled
                onClicked: root.system.toggleWifi()
            }

            ToggleTile {
                visible: root.system.btAvailable
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: root.system.btIcon
                label: "Bluetooth"
                subtitle: !root.system.btEnabled
                    ? "Off"
                    : (root.system.btConnectedCount > 0
                        ? root.system.btConnectedCount + " connected"
                        : "On")
                active: root.system.btEnabled
                onClicked: root.system.toggleBluetooth()
            }

            ToggleTile {
                visible: root.system.hasDnd
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: root.system.dndEnabled ? "󰂛" : "󰂚"
                label: "Do Not Disturb"
                subtitle: root.system.dndEnabled ? "Silenced" : "Active"
                active: root.system.dndEnabled
                onClicked: root.system.toggleDnd()
            }

            ToggleTile {
                visible: root.system.hasNightLight
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰖔"
                label: "Night Light"
                subtitle: root.system.nightLightEnabled ? "4200K warm" : "Off"
                active: root.system.nightLightEnabled
                onClicked: root.system.toggleNightLight()
            }

            ToggleTile {
                visible: root.system.hasPowerProfiles
                Layout.fillWidth: true
                Layout.columnSpan: (root.toggleCount % 2 === 1) ? 2 : 1
                theme: root.theme
                motion: root.motion
                icon: "󰓅"
                label: "Power Mode"
                subtitle: root.system.powerProfileLabel
                active: root.system.powerProfileLabel === "Performance"
                onClicked: root.system.cyclePowerProfile()
            }
        }

        // Compact quick action bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: "󰄀"
                label: "Screenshot"
                onClicked: {
                    root.dismiss()
                    root.system.takeScreenshot()
                }
            }

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: "󰌾"
                label: "Lock"
                onClicked: {
                    root.dismiss()
                    root.system.lockScreen()
                }
            }

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                neutralChrome: true
                icon: "⏻"
                label: "Power"
                onClicked: {
                    root.dismiss()
                    root.system.launchPowerMenu()
                }
            }
        }
    }
}
