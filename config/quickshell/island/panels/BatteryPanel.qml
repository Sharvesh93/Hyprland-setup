import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import "../../components"

// Battery details and power profile panel inside the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property bool active: false

    readonly property int preferredWidth: 390
    readonly property int preferredHeight: {
        let h = 128
        if (system.batteryHealthSupported) h += 24
        if (system.hasPowerProfiles) h += 44
        return h
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: 14
                color: root.theme.accentSoft
                border.width: 1
                border.color: root.theme.accentBorder

                Text {
                    anchors.centerIn: parent
                    text: root.system.batteryIcon
                    color: root.system.batteryCharging ? root.theme.success : root.theme.primary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 20
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    text: root.system.hasBattery
                        ? (root.system.batteryPercent + "% · " + root.system.batteryStateLabel)
                        : "AC Power"
                    color: root.theme.textPrimary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                }

                Text {
                    text: root.system.hasBattery
                        ? (root.system.batteryTimeText + (root.system.batteryPowerWatts > 0 ? (" · " + root.system.batteryPowerWatts + " W") : ""))
                        : "Desktop or battery not reported"
                    color: root.theme.textSecondary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 11
                }
            }
        }

        // Charge progress bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 7
            radius: 3.5
            color: Qt.rgba(1, 1, 1, 0.10)

            Rectangle {
                width: Math.max(8, parent.width * (root.system.batteryPercent / 100.0))
                height: parent.height
                radius: 3.5
                color: root.system.batteryCharging
                    ? root.theme.success
                    : (root.system.batteryPercent <= 20 ? root.theme.error : root.theme.primary)

                Behavior on width {
                    NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                }
            }
        }

        RowLayout {
            visible: root.system.batteryHealthSupported
            Layout.fillWidth: true

            Text {
                text: "Battery health"
                color: root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                Layout.fillWidth: true
            }

            Text {
                text: root.system.batteryHealthPercent + "%"
                color: root.theme.textPrimary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
            }
        }

        // Power profile selector (shown only when power-profiles-daemon is available)
        RowLayout {
            visible: root.system.hasPowerProfiles
            Layout.fillWidth: true
            spacing: 6

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰌪"
                label: "Saver"
                active: root.system.powerProfile === PowerProfile.PowerSaver
                onClicked: root.system.setPowerProfile(PowerProfile.PowerSaver)
            }

            PillButton {
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰊚"
                label: "Balanced"
                active: root.system.powerProfile === PowerProfile.Balanced
                onClicked: root.system.setPowerProfile(PowerProfile.Balanced)
            }

            PillButton {
                visible: root.system.hasPerformanceProfile
                Layout.fillWidth: true
                theme: root.theme
                motion: root.motion
                icon: "󰓅"
                label: "Perf"
                active: root.system.powerProfile === PowerProfile.Performance
                onClicked: root.system.setPowerProfile(PowerProfile.Performance)
            }
        }
    }
}
