import QtQuick
import QtQuick.Layouts
import "../components"

// Top-edge attached compact Liquid Glass pill (collapsed state of the Dynamic Island).
// Contains: Launcher emblem, Clock & short date, Volume, Wi-Fi, Bluetooth, Battery.
// Uses fixed-width telemetry slots so changing volume/battery values never resize or shift the island.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property string activePanel: ""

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

    implicitWidth: Math.max(412, Math.ceil(pillRow.implicitWidth) + 34)
    implicitHeight: root.motion.pillHeight

    RowLayout {
        id: pillRow
        anchors.centerIn: parent
        spacing: 6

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

        // Crisp silver hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            Layout.alignment: Qt.AlignVCenter
            color: Qt.rgba(1, 1, 1, 0.16)
        }

        // Clock & shortened date (opens Control Center)
        PillButton {
            Layout.alignment: Qt.AlignVCenter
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

        // Crisp silver hairline divider
        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            Layout.alignment: Qt.AlignVCenter
            color: Qt.rgba(1, 1, 1, 0.16)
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
            customBg: root.system.batteryCritical
                ? Qt.rgba(root.theme.critical.r, root.theme.critical.g, root.theme.critical.b, 0.20)
                : "transparent"
            customBorder: root.system.batteryCritical
                ? Qt.rgba(root.theme.critical.r, root.theme.critical.g, root.theme.critical.b, 0.52)
                : "transparent"
            horizontalPadding: 8
            verticalPadding: 3
            iconSize: 13
            labelSize: 11
            active: root.activePanel === "battery"
            onClicked: root.togglePanel("battery")
        }
    }
}
