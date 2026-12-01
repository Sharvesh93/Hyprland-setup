import QtQuick
import QtQuick.Layouts

// Interactive glass pill button with restrained hover illumination, soft accent glow,
// subtle brightness lift, and centered alignment.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property string icon: ""
    property string label: ""
    property color accentColor: theme.primary
    property bool active: false
    property int horizontalPadding: 10
    property int verticalPadding: 5
    property int iconSize: 14
    property int labelSize: 12

    signal clicked()

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool pressed: mouseArea.pressed
    readonly property bool iconOnly: icon !== "" && label === ""

    implicitWidth: Math.ceil(contentRow.implicitWidth) + horizontalPadding * 2
    implicitHeight: Math.max(28, Math.ceil(contentRow.implicitHeight) + verticalPadding * 2)
    radius: height / 2
    color: active
        ? theme.accentSoft
        : (pressed
            ? Qt.rgba(1, 1, 1, 0.14)
            : (hovered ? theme.glassHighlight : "transparent"))
    border.width: 1
    border.color: active
        ? theme.accentBorder
        : (hovered ? Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.42) : "transparent")
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }

    // Soft accent-tinted inner glow & subtle top highlight on hover/active
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        opacity: root.active ? 0.85 : (root.hovered ? 0.65 : 0.0)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.14) }
            GradientStop { position: 0.55; color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.10) }
            GradientStop { position: 1.0; color: "transparent" }
        }

        Behavior on opacity {
            NumberAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
        }
    }

    RowLayout {
        id: contentRow
        anchors.centerIn: parent
        anchors.verticalCenterOffset: root.hovered && !root.pressed ? -0.5 : 0
        spacing: 6

        Behavior on anchors.verticalCenterOffset {
            NumberAnimation { duration: 110; easing.type: Easing.OutQuad }
        }

        Text {
            visible: root.icon !== ""
            text: root.icon
            color: root.active
                ? root.theme.primary
                : (root.hovered ? Qt.lighter(root.accentColor, 1.15) : root.accentColor)
            font.family: root.motion.fontFamily
            font.pixelSize: root.iconSize
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
            Layout.preferredWidth: root.iconOnly ? Math.max(16, implicitWidth) : implicitWidth
            Layout.alignment: Qt.AlignVCenter

            Behavior on color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }
        }

        Text {
            visible: root.label !== ""
            text: root.label
            color: root.hovered || root.active ? Qt.lighter(root.theme.textPrimary, 1.08) : root.theme.textPrimary
            font.family: root.motion.fontFamily
            font.pixelSize: root.labelSize
            font.weight: root.active ? Font.DemiBold : Font.Normal
            verticalAlignment: Text.AlignVCenter
            Layout.alignment: Qt.AlignVCenter

            Behavior on color {
                ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
            }
        }
    }

    MouseArea {
        id: mouseArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
