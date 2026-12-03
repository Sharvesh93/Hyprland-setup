import QtQuick
import QtQuick.Layouts
import Quickshell.Bluetooth
import "../../components"

// Bluetooth adapter & device panel inside the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property bool active: false

    readonly property int preferredWidth: 420
    readonly property int preferredHeight: 300

    onActiveChanged: {
        if (active) {
            if (system.btAvailable && system.btEnabled && !system.btDiscovering) {
                system.setBtDiscovering(true)
            }
        } else {
            if (system.btAvailable && system.btDiscovering) {
                system.setBtDiscovering(false)
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: !root.system.btAvailable
                    ? "No Bluetooth adapter"
                    : (root.system.btBlocked
                        ? "Blocked by rfkill"
                        : (!root.system.btEnabled
                            ? "Bluetooth is off"
                            : (root.system.btDiscovering
                                ? "Scanning for devices…"
                                : (root.system.btConnectedCount > 0
                                    ? root.system.btConnectedCount + " connected"
                                    : "Ready"))))
                color: root.system.btBlocked
                    ? root.theme.warning
                    : (root.system.btConnectedCount > 0 ? root.theme.primary : root.theme.textSecondary)
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PillButton {
                visible: root.system.btAvailable && root.system.btEnabled
                theme: root.theme
                motion: root.motion
                icon: "󰂰"
                label: root.system.btDiscovering ? "Stop" : "Scan"
                active: root.system.btDiscovering
                onClicked: root.system.toggleBtDiscovery()
            }

            PillButton {
                visible: root.system.btAvailable
                theme: root.theme
                motion: root.motion
                icon: "󰒓"
                horizontalPadding: 8
                onClicked: root.system.openBluetoothManager()
            }

            PillButton {
                visible: root.system.btAvailable
                theme: root.theme
                motion: root.motion
                label: root.system.btEnabled ? "On" : "Off"
                active: root.system.btEnabled
                onClicked: root.system.toggleBluetooth()
            }
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 5
            visible: root.system.btAvailable && root.system.btEnabled && root.system.btDevices.length > 0
            model: root.system.btDevices

            delegate: Rectangle {
                required property var modelData
                readonly property bool isConnected: !!(modelData && modelData.connected)
                readonly property bool isPaired: !!(modelData && modelData.paired)
                readonly property bool isPairing: !!(modelData && modelData.pairing)
                readonly property bool isTrusted: !!(modelData && modelData.trusted)
                readonly property bool isConnecting: !!(modelData && modelData.state === BluetoothDeviceState.Connecting)
                readonly property bool isDisconnecting: !!(modelData && modelData.state === BluetoothDeviceState.Disconnecting)
                readonly property bool hovered: btMouse.containsMouse

                width: ListView.view.width
                height: 44
                radius: root.motion.controlRadius
                color: isConnected
                    ? root.theme.accentSoft
                    : (hovered ? root.theme.glassTileHover : root.theme.glassTile)
                border.width: 1
                border.color: isConnected ? root.theme.accentBorder : root.theme.glassBorder

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.system.toggleBtDevice(modelData)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 8

                    Text {
                        text: root.system.btDeviceIcon(modelData)
                        color: isConnected ? root.theme.primary : root.theme.textSecondary
                        font.family: root.motion.iconFamily
                        font.pixelSize: 15
                        verticalAlignment: Text.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: (modelData && (modelData.name || modelData.deviceName || modelData.address)) || "Device"
                            color: root.theme.textPrimary
                            font.family: root.motion.fontFamily
                            font.pixelSize: 12
                            font.weight: isConnected ? Font.Medium : Font.Normal
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: {
                                if (isPairing) return "Pairing…"
                                if (isConnecting) return "Connecting…"
                                if (isDisconnecting) return "Disconnecting…"
                                if (isConnected) return isTrusted ? "Connected · Trusted" : "Connected"
                                if (isPaired) return isTrusted ? "Saved · Trusted" : "Saved"
                                return "Available to pair"
                            }
                            color: isConnected ? root.theme.primary : root.theme.textSecondary
                            font.family: root.motion.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Text {
                        visible: !!(modelData && modelData.batteryAvailable)
                        text: modelData ? Math.round(modelData.battery * 100) + "%" : ""
                        color: root.theme.textSecondary
                        font.family: root.motion.monoFamily
                        font.pixelSize: 11
                        verticalAlignment: Text.AlignVCenter
                    }

                    // Trust / Untrust button for paired devices
                    PillButton {
                        visible: isPaired
                        theme: root.theme
                        motion: root.motion
                        neutralChrome: false
                        icon: isTrusted ? "󰒘" : "󰦝"
                        iconSize: 12
                        horizontalPadding: 7
                        verticalPadding: 3
                        active: isTrusted
                        onClicked: root.system.toggleBtTrust(modelData)
                    }

                    // Forget / Unpair button for paired devices
                    PillButton {
                        visible: isPaired
                        theme: root.theme
                        motion: root.motion
                        neutralChrome: true
                        accentColor: root.theme.error
                        icon: "󰆴"
                        iconSize: 12
                        horizontalPadding: 7
                        verticalPadding: 3
                        onClicked: root.system.forgetBtDevice(modelData)
                    }

                    // Primary Connect / Disconnect / Pair / Cancel action pill
                    PillButton {
                        theme: root.theme
                        motion: root.motion
                        neutralChrome: !isConnected
                        label: isPairing
                            ? "Cancel"
                            : (isConnected ? "Disconnect" : (isPaired ? "Connect" : "Pair"))
                        labelSize: 10
                        horizontalPadding: 8
                        verticalPadding: 3
                        active: isConnected
                        onClicked: root.system.toggleBtDevice(modelData)
                    }
                }
            }
        }

        Item {
            visible: !root.system.btAvailable || !root.system.btEnabled || root.system.btDevices.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.centerIn: parent
                text: !root.system.btAvailable
                    ? "No Bluetooth adapter found"
                    : (!root.system.btEnabled
                        ? "Bluetooth is turned off"
                        : (root.system.btDiscovering ? "Searching for nearby devices…" : "No Bluetooth devices nearby — click Scan"))
                color: root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
