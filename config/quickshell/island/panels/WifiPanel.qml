import QtQuick
import QtQuick.Layouts
import "../../components"

// Wi-Fi control panel inside the Dynamic Island.
Item {
    id: root

    required property QtObject theme
    required property QtObject system
    required property QtObject motion
    property bool active: false

    property string pendingSsid: ""
    property bool passwordPromptOpen: false

    readonly property int preferredWidth: 390
    readonly property int preferredHeight: passwordPromptOpen ? 320 : 284

    onActiveChanged: {
        if (active) {
            passwordPromptOpen = false
            pendingSsid = ""
            passInput.text = ""
            system.refreshWifi(true)
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: !root.system.wifiAvailable
                    ? "No Wi-Fi adapter"
                    : (root.system.wifiEnabled
                        ? (root.system.wifiSsid || "Disconnected")
                        : "Wi-Fi is off")
                color: root.system.wifiSsid ? root.theme.primary : root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            PillButton {
                visible: root.system.wifiAvailable && root.system.wifiEnabled
                theme: root.theme
                motion: root.motion
                icon: "󰑐"
                horizontalPadding: 8
                onClicked: root.system.refreshWifi(true)
            }

            PillButton {
                visible: root.system.wifiAvailable
                theme: root.theme
                motion: root.motion
                label: root.system.wifiEnabled ? "On" : "Off"
                active: root.system.wifiEnabled
                onClicked: root.system.toggleWifi()
            }
        }

        // Inline password entry for secured networks
        Rectangle {
            visible: root.passwordPromptOpen
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            radius: root.motion.controlRadius
            color: root.theme.glassTile
            border.width: 1
            border.color: root.theme.accentBorder

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 6
                spacing: 6

                TextInput {
                    id: passInput
                    Layout.fillWidth: true
                    echoMode: TextInput.Password
                    color: root.theme.textPrimary
                    font.family: root.motion.fontFamily
                    font.pixelSize: 11
                    clip: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Password for " + root.pendingSsid + "…"
                        color: root.theme.textSecondary
                        font.family: root.motion.fontFamily
                        font.pixelSize: 11
                        visible: passInput.text === ""
                    }

                    Keys.onReturnPressed: {
                        root.system.connectWifi(root.pendingSsid, passInput.text)
                        root.passwordPromptOpen = false
                        passInput.text = ""
                    }
                }

                PillButton {
                    theme: root.theme
                    motion: root.motion
                    label: "Join"
                    active: true
                    onClicked: {
                        root.system.connectWifi(root.pendingSsid, passInput.text)
                        root.passwordPromptOpen = false
                        passInput.text = ""
                    }
                }
            }
        }

        Text {
            visible: root.system.wifiError !== ""
            Layout.fillWidth: true
            text: root.system.wifiError
            color: root.theme.error
            font.family: root.motion.fontFamily
            font.pixelSize: 10
            elide: Text.ElideRight
        }

        ListView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 5
            visible: root.system.wifiAvailable && root.system.wifiEnabled
            model: root.system.wifiNetworks

            delegate: Rectangle {
                required property var modelData
                readonly property bool isActive: !!modelData.active
                readonly property bool hovered: rowMouse.containsMouse

                width: ListView.view.width
                height: 36
                radius: root.motion.controlRadius
                color: isActive
                    ? root.theme.accentSoft
                    : (hovered ? root.theme.glassTileHover : root.theme.glassTile)
                border.width: 1
                border.color: isActive ? root.theme.accentBorder : root.theme.glassBorder

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: modelData.signal >= 75 ? "󰤨"
                            : (modelData.signal >= 50 ? "󰤥"
                            : (modelData.signal >= 25 ? "󰤢" : "󰤟"))
                        color: isActive ? root.theme.primary : root.theme.textSecondary
                        font.family: root.motion.iconFamily
                        font.pixelSize: 14
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        text: modelData.ssid
                        color: root.theme.textPrimary
                        font.family: root.motion.fontFamily
                        font.pixelSize: 12
                        font.weight: isActive ? Font.Medium : Font.Normal
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        visible: !!modelData.secured && !isActive
                        text: "󰌾"
                        color: root.theme.textSecondary
                        font.family: root.motion.iconFamily
                        font.pixelSize: 11
                        verticalAlignment: Text.AlignVCenter
                    }

                    Text {
                        text: isActive ? "Connected" : (modelData.signal + "%")
                        color: isActive ? root.theme.primary : root.theme.textSecondary
                        font.family: isActive ? root.motion.fontFamily : root.motion.monoFamily
                        font.pixelSize: 11
                        verticalAlignment: Text.AlignVCenter
                    }
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.system.wifiBusy
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (isActive) {
                            root.system.disconnectWifi()
                        } else if (modelData.secured) {
                            root.pendingSsid = modelData.ssid
                            root.passwordPromptOpen = true
                            passInput.forceActiveFocus()
                        } else {
                            root.system.connectWifi(modelData.ssid, "")
                        }
                    }
                }
            }
        }

        Item {
            visible: !root.system.wifiAvailable || !root.system.wifiEnabled || root.system.wifiNetworks.length === 0
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.centerIn: parent
                text: !root.system.wifiAvailable
                    ? "No Wi-Fi adapter detected"
                    : (!root.system.wifiEnabled ? "Wi-Fi is turned off" : "Scanning for networks…")
                color: root.theme.textSecondary
                font.family: root.motion.fontFamily
                font.pixelSize: 11
            }
        }
    }
}
