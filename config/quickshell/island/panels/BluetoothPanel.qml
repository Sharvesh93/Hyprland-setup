import QtQuick
import QtQuick.Layouts
import "../../components"

// Bluetooth adapter & device panel inside the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property bool active: false

    readonly property int preferredWidth: 390
    readonly property int preferredHeight: 284

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: !root.system.btAvailable
                    ? "No Bluetooth adapter"
                    : (!root.system.btEnabled
                        ? "Bluetooth is off"
                        : (root.system.btConnectedCount > 0
                            ? root.system.btConnectedCount + " connected"
                            : "Ready"))
                color: root.system.btConnectedCount > 0 ? root.theme.primary : root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
                Layout.fillWidth: true
            }

            PillButton {
                visible: root.system.btAvailable && root.system.btEnabled
                theme: root.theme
                motion: root.motion
                icon: "󰂰"
                label: root.system.btDiscovering ? "Scanning" : "Scan"
                active: root.system.btDiscovering
                onClicked: root.system.toggleBtDiscovery()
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
                readonly property bool hovered: btMouse.containsMouse

                width: ListView.view.width
                height: 38
                radius: root.motion.controlRadius
                color: isConnected
                    ? root.theme.accentSoft
                    : (hovered ? root.theme.glassTileHover : root.theme.glassTile)
                border.width: 1
                border.color: isConnected ? root.theme.accentBorder : root.theme.glassBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: isConnected ? "󰂱" : "󰂯"
                        color: isConnected ? root.theme.primary : root.theme.textSecondary
                        font.family: root.motion.fontFamily
                        font.pixelSize: 14
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        text: (modelData && (modelData.name || modelData.deviceName || modelData.address)) || "Device"
                        color: root.theme.textPrimary
                        font.family: root.motion.fontFamily
                        font.pixelSize: 12
                        font.weight: isConnected ? Font.DemiBold : Font.Normal
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        visible: !!(modelData && modelData.batteryAvailable)
                        text: modelData ? Math.round(modelData.battery * 100) + "%" : ""
                        color: root.theme.textSecondary
                        font.family: root.motion.fontFamily
                        font.pixelSize: 10
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        text: isConnected ? "Connected" : (isPaired ? "Saved" : "Pair")
                        color: isActiveOrConnected(isConnected)
                        font.family: root.motion.fontFamily
                        font.pixelSize: 10
                        verticalAlignment: Text.AlignVCenter

                        function isActiveOrConnected(c) {
                            return c ? root.theme.primary : root.theme.textSecondary
                        }
                    }
                }

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.system.toggleBtDevice(modelData)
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
                    : (!root.system.btEnabled ? "Bluetooth is turned off" : "No Bluetooth devices nearby")
                color: root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
