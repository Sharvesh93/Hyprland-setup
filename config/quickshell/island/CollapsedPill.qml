import QtQuick
import QtQuick.Layouts
import "../components"

// Compact centered floating pill status bar (collapsed state of the island).
// Contains ONLY: Spider-Man application launcher, Clock, Wi-Fi, Bluetooth, and Battery.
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

        // Application launcher button (Spider-Man vector emblem)
        Rectangle {
            id: launcherBtn
            readonly property bool hovered: launcherMouse.containsMouse
            readonly property bool pressed: launcherMouse.pressed

            Layout.preferredWidth: 32
            Layout.preferredHeight: 28
            Layout.alignment: Qt.AlignVCenter
            radius: 14
            color: pressed
                ? Qt.rgba(1, 1, 1, 0.14)
                : (hovered ? root.theme.glassHighlight : "transparent")
            border.width: 1
            border.color: hovered
                ? Qt.rgba(root.theme.primary.r, root.theme.primary.g, root.theme.primary.b, 0.42)
                : "transparent"
            clip: true

            Behavior on color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }
            Behavior on border.color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }

            // Restrained accent hover glow
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                opacity: launcherBtn.hovered ? 0.70 : 0.0
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.14) }
                    GradientStop { position: 0.6; color: Qt.rgba(root.theme.primary.r, root.theme.primary.g, root.theme.primary.b, 0.10) }
                    GradientStop { position: 1.0; color: "transparent" }
                }

                Behavior on opacity {
                    NumberAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
                }
            }

            SpiderEmblem {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: launcherBtn.hovered && !launcherBtn.pressed ? -0.5 : 0
                size: 16
                color: launcherBtn.hovered ? root.theme.primary : root.theme.textPrimary

                Behavior on anchors.verticalCenterOffset {
                    NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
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

        // Subtle glass divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: 1
            Layout.rightMargin: 1
            color: root.theme.glassBorder
        }

        // Clock & date (opens Quick Settings)
        PillButton {
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            label: root.system.timeText + " · " + root.system.dateShort
            labelSize: 12
            horizontalPadding: 9
            active: root.activePanel === "settings"
            onClicked: root.togglePanel("settings")
        }

        // Subtle glass divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 14
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: 1
            Layout.rightMargin: 1
            color: root.theme.glassBorder
        }

        // Wi-Fi status
        PillButton {
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            icon: root.system.wifiIcon
            accentColor: root.system.wifiEnabled
                ? (root.system.wifiSsid ? root.theme.primary : root.theme.textSecondary)
                : root.theme.outline
            horizontalPadding: 8
            active: root.activePanel === "wifi"
            onClicked: root.togglePanel("wifi")
        }

        // Bluetooth status
        PillButton {
            Layout.alignment: Qt.AlignVCenter
            theme: root.theme
            motion: root.motion
            icon: root.system.btIcon
            accentColor: root.system.btEnabled
                ? (root.system.btConnectedCount > 0 ? root.theme.secondary : root.theme.textPrimary)
                : root.theme.outline
            horizontalPadding: 8
            active: root.activePanel === "bluetooth"
            onClicked: root.togglePanel("bluetooth")
        }

        // Battery status and percentage (never clipped)
        PillButton {
            id: batteryBtn
            Layout.alignment: Qt.AlignVCenter
            Layout.minimumWidth: implicitWidth
            theme: root.theme
            motion: root.motion
            icon: root.system.batteryIcon
            label: root.system.hasBattery ? (root.system.batteryPercent + "%") : "AC"
            accentColor: root.system.batteryCharging
                ? root.theme.success
                : (root.system.hasBattery && root.system.batteryPercent <= 20
                    ? root.theme.error
                    : root.theme.tertiary)
            horizontalPadding: 9
            labelSize: 11
            active: root.activePanel === "battery"
            onClicked: root.togglePanel("battery")
        }
    }
}
