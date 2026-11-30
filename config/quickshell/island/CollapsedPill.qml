import QtQuick
import QtQuick.Layouts
import "../components"

// Compact centered floating pill status bar (collapsed state of the island).
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property string activePanel: ""

    signal togglePanel(string panelId)

    implicitWidth: pillRow.implicitWidth + 14
    implicitHeight: 36

    RowLayout {
        id: pillRow
        anchors.centerIn: parent
        spacing: 2

        // Application launcher button
        PillButton {
            theme: root.theme
            motion: root.motion
            icon: "󰀻"
            iconSize: 15
            horizontalPadding: 8
            onClicked: root.system.launchAppMenu()
        }

        // Subtle divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: root.theme.glassBorder
            Layout.leftMargin: 2
            Layout.rightMargin: 2
        }

        // Active theme dot (opens Theme Selector)
        Rectangle {
            Layout.preferredWidth: 24
            Layout.preferredHeight: 24
            radius: 12
            color: themeDotMouse.containsMouse ? root.theme.glassHighlight : "transparent"

            Rectangle {
                anchors.centerIn: parent
                width: 10
                height: 10
                radius: 5
                color: root.theme.primary
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.35)

                Behavior on color {
                    ColorAnimation { duration: root.motion.colorDuration }
                }
            }

            MouseArea {
                id: themeDotMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePanel("themes")
            }
        }

        // Clock & date (opens Quick Settings)
        PillButton {
            theme: root.theme
            motion: root.motion
            label: root.system.timeText + "  ·  " + root.system.dateShort
            labelSize: 12
            horizontalPadding: 8
            active: root.activePanel === "settings"
            onClicked: root.togglePanel("settings")
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            color: root.theme.glassBorder
            Layout.leftMargin: 2
            Layout.rightMargin: 2
        }

        // Wi-Fi status
        PillButton {
            theme: root.theme
            motion: root.motion
            icon: root.system.wifiIcon
            accentColor: root.system.wifiEnabled
                ? (root.system.wifiSsid ? root.theme.primary : root.theme.textSecondary)
                : root.theme.outline
            horizontalPadding: 7
            active: root.activePanel === "wifi"
            onClicked: root.togglePanel("wifi")
        }

        // Bluetooth status
        PillButton {
            theme: root.theme
            motion: root.motion
            icon: root.system.btIcon
            accentColor: root.system.btEnabled
                ? (root.system.btConnectedCount > 0 ? root.theme.secondary : root.theme.textPrimary)
                : root.theme.outline
            horizontalPadding: 7
            active: root.activePanel === "bluetooth"
            onClicked: root.togglePanel("bluetooth")
        }

        // Battery status and percentage
        PillButton {
            theme: root.theme
            motion: root.motion
            icon: root.system.batteryIcon
            label: root.system.hasBattery ? (root.system.batteryPercent + "%") : "AC"
            accentColor: root.system.batteryCharging
                ? root.theme.success
                : (root.system.hasBattery && root.system.batteryPercent <= 20
                    ? root.theme.error
                    : root.theme.tertiary)
            horizontalPadding: 8
            labelSize: 11
            active: root.activePanel === "battery"
            onClicked: root.togglePanel("battery")
        }
    }
}
