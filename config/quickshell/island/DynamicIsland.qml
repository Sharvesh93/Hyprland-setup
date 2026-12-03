import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import "../components"
import "panels"

// Centered Dynamic Island: collapses to a compact floating status pill and
// morphs smoothly into Quick Settings, Theme, Wallpaper, Wi-Fi, Bluetooth,
// and Battery panels with responsive sizing and layered Liquid Glass.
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
            wallpaperPanel.activateFocus()
        } else if (currentPanel === "themes") {
            themePanel.activateFocus()
        }
    }

    function collapse() {
        currentPanel = ""
    }

    readonly property var navTabs: [
        { id: "settings", icon: "󰒓", title: "Quick Settings" },
        { id: "themes", icon: "󰏘", title: "Themes" },
        { id: "wallpapers", icon: "󰸉", title: "Wallpapers" },
        { id: "wifi", icon: "󰤨", title: "Wi-Fi" },
        { id: "bluetooth", icon: "󰂯", title: "Bluetooth" },
        { id: "battery", icon: "󰁹", title: "Power" }
    ]

    readonly property string activeTitle: {
        for (let i = 0; i < navTabs.length; i++) {
            if (navTabs[i].id === currentPanel) return navTabs[i].title
        }
        return "Quick Settings"
    }

    // Responsive bounds so panels never overflow smaller displays (e.g., 1280x720)
    readonly property int availableWidth: Math.max(320, (screen ? screen.width - 32 : 680))
    readonly property int availableHeight: Math.max(260, (screen ? screen.height - 64 : 520))

    readonly property int desiredWidth: {
        if (!expanded) return collapsedPill.implicitWidth
        if (currentPanel === "themes") return themePanel.preferredWidth
        if (currentPanel === "wallpapers") return wallpaperPanel.preferredWidth
        if (currentPanel === "wifi") return wifiPanel.preferredWidth
        if (currentPanel === "bluetooth") return bluetoothPanel.preferredWidth
        if (currentPanel === "battery") return batteryPanel.preferredWidth
        return quickSettingsPanel.preferredWidth
    }

    readonly property int desiredHeight: {
        if (!expanded) return collapsedPill.implicitHeight
        const headerOffset = 70
        if (currentPanel === "themes") return themePanel.preferredHeight + headerOffset
        if (currentPanel === "wallpapers") return wallpaperPanel.preferredHeight + headerOffset
        if (currentPanel === "wifi") return wifiPanel.preferredHeight + headerOffset
        if (currentPanel === "bluetooth") return bluetoothPanel.preferredHeight + headerOffset
        if (currentPanel === "battery") return batteryPanel.preferredHeight + headerOffset
        return quickSettingsPanel.preferredHeight + headerOffset
    }

    readonly property int targetWidth: Math.min(desiredWidth, availableWidth)
    readonly property int targetHeight: Math.min(desiredHeight, availableHeight)

    anchors {
        top: true
    }
    margins {
        top: 0
    }

    // Extra side/bottom padding accommodates soft depth shadow rings without clipping.
    readonly property int shadowPad: 14
    implicitWidth: Math.min(760, availableWidth + shadowPad * 2)
    implicitHeight: Math.min(480, availableHeight + shadowPad)
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: motion.pillHeight
    color: "transparent"
    surfaceFormat.opaque: false

    WlrLayershell.namespace: "minimal-island"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: expanded ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: islandShell
    }

    // Do not set BackgroundEffect.blurRegion here: Wayland blur regions are axis-aligned
    // rectangles and force compositor blur outside rounded pill corners. Hyprland's
    // minimal-island hl.layer_rule uses ignore_alpha for true per-pixel rounded blur.

    // Click outside the Dynamic Island closes it cleanly.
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

        // Soft 3-tier outer depth shadow rings (alpha stays strictly <= 0.12 < ignore_alpha 0.14
        // so Hyprland never blurs outside the rounded glass boundary; top corners flush with edge).
        Rectangle {
            anchors.left: islandShell.left
            anchors.right: islandShell.right
            anchors.top: islandShell.top
            anchors.bottom: islandShell.bottom
            anchors.leftMargin: -4
            anchors.rightMargin: -4
            anchors.bottomMargin: -4
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: islandShell.cornerRadius + 4
            bottomRightRadius: islandShell.cornerRadius + 4
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(0, 0, 0, islandWindow.expanded ? 0.06 : 0.04)
        }

        Rectangle {
            anchors.left: islandShell.left
            anchors.right: islandShell.right
            anchors.top: islandShell.top
            anchors.bottom: islandShell.bottom
            anchors.leftMargin: -2
            anchors.rightMargin: -2
            anchors.bottomMargin: -2
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: islandShell.cornerRadius + 2
            bottomRightRadius: islandShell.cornerRadius + 2
            color: "transparent"
            border.width: 2
            border.color: Qt.rgba(0, 0, 0, islandWindow.expanded ? 0.09 : 0.07)
        }

        Rectangle {
            anchors.left: islandShell.left
            anchors.right: islandShell.right
            anchors.top: islandShell.top
            anchors.bottom: islandShell.bottom
            anchors.leftMargin: -1
            anchors.rightMargin: -1
            anchors.bottomMargin: -1
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: islandShell.cornerRadius + 1
            bottomRightRadius: islandShell.cornerRadius + 1
            color: "transparent"
            border.width: 1
            border.color: Qt.rgba(0, 0, 0, islandWindow.expanded ? 0.12 : 0.10)
        }

        GlassSurface {
            id: islandShell
            theme: islandWindow.theme
            motion: islandWindow.motion
            elevated: islandWindow.expanded
            topAttached: true
            cornerRadius: islandWindow.expanded ? islandWindow.motion.islandRadius : islandWindow.motion.pillRadius

            anchors.top: parent.top
            anchors.topMargin: 0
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
                anchors.margins: 15
                spacing: 10
                visible: opacity > 0.01
                opacity: islandWindow.expanded ? 1 : 0
                enabled: islandWindow.expanded

                Behavior on opacity {
                    NumberAnimation { duration: islandWindow.motion.contentFadeDuration; easing.type: Easing.OutQuad }
                }

                // Refined mac-inspired header: weighted title + subtle silver tab pills + close
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: islandWindow.activeTitle
                        color: islandWindow.theme.textPrimary
                        font.family: islandWindow.motion.fontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.letterSpacing: -0.15
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        spacing: 3
                        Layout.alignment: Qt.AlignVCenter

                        Repeater {
                            model: islandWindow.navTabs

                            delegate: PillButton {
                                required property var modelData
                                theme: islandWindow.theme
                                motion: islandWindow.motion
                                icon: modelData.icon
                                iconSize: 13
                                neutralChrome: true
                                accentColor: islandWindow.currentPanel === modelData.id
                                    ? islandWindow.theme.textPrimary
                                    : islandWindow.theme.textSecondary
                                horizontalPadding: 7
                                verticalPadding: 4
                                active: islandWindow.currentPanel === modelData.id
                                onClicked: islandWindow.open(modelData.id)
                            }
                        }
                    }

                    PillButton {
                        theme: islandWindow.theme
                        motion: islandWindow.motion
                        icon: "✕"
                        iconSize: 10
                        neutralChrome: true
                        accentColor: islandWindow.theme.textSecondary
                        horizontalPadding: 7
                        verticalPadding: 4
                        onClicked: islandWindow.collapse()
                    }
                }

                // Crisp hairline glass separator
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Qt.rgba(1, 1, 1, 0.11)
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
                        onDismiss: islandWindow.collapse()
                    }

                    WallpaperPanel {
                        id: wallpaperPanel
                        anchors.fill: parent
                        theme: islandWindow.theme
                        motion: islandWindow.motion
                        active: islandWindow.currentPanel === "wallpapers"
                        visible: active
                        onDismiss: islandWindow.collapse()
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
