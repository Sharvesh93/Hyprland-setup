import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "panels"

// Centered Dynamic Island: collapses to a compact floating status pill and
// morphs smoothly into Theme, Wallpaper, Quick Settings, Wi-Fi, Bluetooth,
// and Battery panels.
PanelWindow {
    id: islandWindow

    required property QtObject theme
    required property QtObject system
    required property QtObject motion

    property string currentPanel: ""
    readonly property bool expanded: currentPanel !== ""

    function toggle(panelId) {
        if (currentPanel === panelId) {
            collapse()
        } else {
            open(panelId)
        }
    }

    function open(panelId) {
        currentPanel = panelId || "settings"
        focusRoot.forceActiveFocus()
        if (currentPanel === "wallpapers") {
            wallpaperPanel.focusSearch()
        }
    }

    function collapse() {
        currentPanel = ""
    }

    readonly property var navTabs: [
        { id: "settings", icon: "󰒓", label: "Quick" },
        { id: "themes", icon: "󰏘", label: "Themes" },
        { id: "wallpapers", icon: "󰸉", label: "Walls" },
        { id: "wifi", icon: "󰤨", label: "Wi-Fi" },
        { id: "bluetooth", icon: "󰂯", label: "BT" },
        { id: "battery", icon: "󰁹", label: "Power" }
    ]

    readonly property int targetWidth: {
        if (!expanded) return collapsedPill.implicitWidth
        if (currentPanel === "themes") return themePanel.preferredWidth
        if (currentPanel === "wallpapers") return wallpaperPanel.preferredWidth
        if (currentPanel === "wifi") return wifiPanel.preferredWidth
        if (currentPanel === "bluetooth") return bluetoothPanel.preferredWidth
        if (currentPanel === "battery") return batteryPanel.preferredWidth
        return quickSettingsPanel.preferredWidth
    }

    readonly property int targetHeight: {
        if (!expanded) return collapsedPill.implicitHeight
        const headerOffset = 58
        if (currentPanel === "themes") return themePanel.preferredHeight + headerOffset
        if (currentPanel === "wallpapers") return wallpaperPanel.preferredHeight + headerOffset
        if (currentPanel === "wifi") return wifiPanel.preferredHeight + headerOffset
        if (currentPanel === "bluetooth") return bluetoothPanel.preferredHeight + headerOffset
        if (currentPanel === "battery") return batteryPanel.preferredHeight + headerOffset
        return quickSettingsPanel.preferredHeight + headerOffset
    }

    anchors {
        top: true
    }
    margins {
        top: 8
    }

    // Keep layer surface sized to maximum expanded geometry so animations never
    // resize the Wayland surface; `mask` restricts input strictly to `islandShell`.
    implicitWidth: 660
    implicitHeight: 410
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 44
    color: "transparent"

    WlrLayershell.namespace: "minimal-island"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: islandShell
    }

    // Click outside the Dynamic Island surface closes it cleanly.
    HyprlandFocusGrab {
        active: islandWindow.expanded
        windows: [islandWindow]
        onCleared: islandWindow.collapse()
    }

    FocusScope {
        id: focusRoot
        anchors.fill: parent
        focus: islandWindow.expanded

        Keys.onEscapePressed: function(event) {
            if (islandWindow.expanded) {
                islandWindow.collapse()
                event.accepted = true
            }
        }

        GlassSurface {
            id: islandShell
            theme: islandWindow.theme
            motion: islandWindow.motion
            elevated: islandWindow.expanded
            cornerRadius: islandWindow.expanded ? islandWindow.motion.islandRadius : islandWindow.motion.pillRadius

            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            width: islandWindow.targetWidth
            height: islandWindow.targetHeight

            Behavior on width {
                NumberAnimation {
                    duration: islandWindow.expanded ? islandWindow.motion.expandDuration : islandWindow.motion.collapseDuration
                    easing.type: islandWindow.expanded ? islandWindow.motion.expandEasing : islandWindow.motion.collapseEasing
                }
            }
            Behavior on height {
                NumberAnimation {
                    duration: islandWindow.expanded ? islandWindow.motion.expandDuration : islandWindow.motion.collapseDuration
                    easing.type: islandWindow.expanded ? islandWindow.motion.expandEasing : islandWindow.motion.collapseEasing
                }
            }
            Behavior on cornerRadius {
                NumberAnimation {
                    duration: islandWindow.expanded ? islandWindow.motion.expandDuration : islandWindow.motion.collapseDuration
                    easing.type: islandWindow.motion.expandEasing
                }
            }

            // Collapsed status pill
            CollapsedPill {
                id: collapsedPill
                anchors.centerIn: parent
                theme: islandWindow.theme
                system: islandWindow.system
                motion: islandWindow.motion
                activePanel: islandWindow.currentPanel
                visible: opacity > 0.01
                opacity: islandWindow.expanded ? 0 : 1
                enabled: !islandWindow.expanded
                onTogglePanel: function(panelId) { islandWindow.toggle(panelId) }

                Behavior on opacity {
                    NumberAnimation { duration: islandWindow.motion.contentFadeDuration; easing.type: Easing.OutQuad }
                }
            }

            // Expanded Dynamic Island content
            ColumnLayout {
                id: expandedContainer
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10
                visible: opacity > 0.01
                opacity: islandWindow.expanded ? 1 : 0
                enabled: islandWindow.expanded

                Behavior on opacity {
                    NumberAnimation { duration: islandWindow.motion.contentFadeDuration; easing.type: Easing.OutQuad }
                }

                // Compact island navigation header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    Repeater {
                        model: islandWindow.navTabs

                        delegate: PillButton {
                            required property var modelData
                            theme: islandWindow.theme
                            motion: islandWindow.motion
                            icon: modelData.icon
                            label: modelData.label
                            iconSize: 13
                            labelSize: 11
                            horizontalPadding: 8
                            verticalPadding: 3
                            active: islandWindow.currentPanel === modelData.id
                            onClicked: islandWindow.open(modelData.id)
                        }
                    }

                    Item { Layout.fillWidth: true }

                    PillButton {
                        theme: islandWindow.theme
                        motion: islandWindow.motion
                        icon: "󰀻"
                        iconSize: 13
                        horizontalPadding: 7
                        verticalPadding: 3
                        onClicked: {
                            islandWindow.collapse()
                            islandWindow.system.launchAppMenu()
                        }
                    }

                    PillButton {
                        theme: islandWindow.theme
                        motion: islandWindow.motion
                        icon: "✕"
                        iconSize: 11
                        horizontalPadding: 7
                        verticalPadding: 3
                        onClicked: islandWindow.collapse()
                    }
                }

                // Subtle separator
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: islandWindow.theme.glassBorder
                }

                // Active panel stack
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    QuickSettingsPanel {
                        id: quickSettingsPanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        system: islandWindow.system
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "settings"
                        visible: active
                        onSwitchTab: function(tabId) { islandWindow.open(tabId) }
                        onDismiss: islandWindow.collapse()
                    }

                    ThemePanel {
                        id: themePanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "themes"
                        visible: active
                    }

                    WallpaperPanel {
                        id: wallpaperPanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "wallpapers"
                        visible: active
                    }

                    WifiPanel {
                        id: wifiPanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        system: islandWindow.system
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "wifi"
                        visible: active
                    }

                    BluetoothPanel {
                        id: bluetoothPanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        system: islandWindow.system
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "bluetooth"
                        visible: active
                    }

                    BatteryPanel {
                        id: batteryPanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        system: islandWindow.system
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "battery"
                        visible: active
                    }
                }
            }
        }
    }
}
