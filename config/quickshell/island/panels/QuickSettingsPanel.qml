import QtQuick
import QtQuick.Layouts
import "../../components"

// Quick Settings panel inside the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property bool active: false

    signal switchTab(string tabId)
    signal dismiss()

    readonly property int preferredWidth: 380
    readonly property int preferredHeight: system.hasBacklight ? 298 : 252

    onActiveChanged: {
        if (active) {
            system.refreshBrightness()
            system.refreshToggles()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        SliderRow {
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
            Layout.fillWidth: true
            columns: 2
            rowSpacing: 8
            columnSpacing: 8

            ToggleTile {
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
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰓅"
                label: "Power Mode"
                subtitle: root.system.powerProfileLabel
                active: root.system.powerProfileLabel === "Performance"
                onClicked: root.system.cyclePowerProfile()
            }

            ToggleTile {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰏘"
                label: "Theme"
                subtitle: root.theme.activeThemeId
                active: false
                onClicked: root.switchTab("themes")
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
                icon: "󰸉"
                label: "Walls"
                onClicked: root.switchTab("wallpapers")
            }

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰄀"
                label: "Shot"
                onClicked: {
                    root.dismiss()
                    root.system.takeScreenshot()
                }
            }

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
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
                icon: "⏻"
                label: "Power"
                accentColor: root.theme.error
                onClicked: {
                    root.dismiss()
                    root.system.launchPowerMenu()
                }
            }
        }
    }
}
