import QtQuick
import QtQuick.Layouts
import "../components"

// Compact centered floating pill status bar (collapsed state of the Dynamic Island).
// Contains ONLY: Spider-Man application launcher, Clock & date, Wi-Fi, Bluetooth, Battery.
// Uses strictly neutral silver/frosted-white chrome with mac-inspired spacing & typography.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property string activePanel: ""

    signal togglePanel(string panelId)

    implicitWidth: Math.ceil(pillRow.implicitWidth) + 22
    implicitHeight: root.motion.pillHeight

    RowLayout {
        id: pillRow
        anchors.centerIn: parent
        spacing: 4

        // Application launcher button (Spider-Man vector emblem, neutral frosted white)
        Rectangle {
            id: launcherBtn
            readonly property bool hovered: launcherMouse.containsMouse
            readonly property bool pressed: launcherMouse.pressed

            Layout.preferredWidth: 30
            Layout.preferredHeight: 26
            Layout.alignment: Qt.AlignVCenter
            radius: 13
            color: pressed
                ? Qt.rgba(1, 1, 1, 0.16)
                : (hovered ? root.theme.glassHighlight : "transparent")
            border.width: 1
            border.color: hovered ? Qt.rgba(1, 1, 1, 0.24) : "transparent"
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
                size: 15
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

        // Crisp silver hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 13
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: 1
            Layout.rightMargin: 1
            color: Qt.rgba(1, 1, 1, 0.16)
        }

        // Clock & date (opens Control Center)
        PillButton {
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            neutralChrome: true
            label: root.system.timeText + "  ·  " + root.system.dateShort
            labelSize: 12
            horizontalPadding: 9
            active: root.activePanel === "settings"
            onClicked: root.togglePanel("settings")
        }

        // Crisp silver hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 13
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: 1
            Layout.rightMargin: 1
            color: Qt.rgba(1, 1, 1, 0.16)
        }

        // Wi-Fi status (neutral frosted white / soft silver)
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
            iconSize: 13
            active: root.activePanel === "wifi"
            onClicked: root.togglePanel("wifi")
        }

        // Bluetooth status (neutral frosted white / soft silver)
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
            iconSize: 13
            active: root.activePanel === "bluetooth"
            onClicked: root.togglePanel("bluetooth")
        }

        // Battery status and percentage (neutral frosted white; restrained emerald only when charging)
        PillButton {
            id: batteryBtn
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: implicitWidth
            theme: root.theme
            motion: root.motion
            neutralChrome: true
            icon: root.system.batteryIcon
            label: root.system.hasBattery ? (root.system.batteryPercent + "%") : "AC"
            accentColor: (root.system.hasBattery && !root.system.batteryCharging && root.system.batteryPercent <= 15)
                ? root.theme.error
                : root.theme.textPrimary
            horizontalPadding: 8
            iconSize: 13
            labelSize: 12
            active: root.activePanel === "battery"
            onClicked: root.togglePanel("battery")
        }
    }
}
