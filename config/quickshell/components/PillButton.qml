import QtQuick
import QtQuick.Layouts

// Interactive glass pill button with neutral silver hover illumination, crisp typography,
// subtle brightness lift, and smooth pressed state.
Rectangle {
    id: root

    required property QtObject theme
    required property QtObject motion
    property string icon: ""
    property string label: ""
    property color accentColor: theme.textPrimary
    property bool active: false
    property bool neutralChrome: true
    property int horizontalPadding: 10
    property int verticalPadding: 3
    property int iconSize: 13
    property int labelSize: 12
    property int labelFixedWidth: 0
    property string labelFontFamily: motion.fontFamily
    property color customBg: "transparent"
    property color customBorder: "transparent"

    signal clicked()
    signal secondaryClicked()
    signal wheelScrolled(int deltaY)

    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool pressed: mouseArea.pressed
    readonly property bool iconOnly: icon !== "" && label === ""

    implicitWidth: Math.ceil(contentRow.implicitWidth) + horizontalPadding * 2
    implicitHeight: Math.max(22, Math.ceil(contentRow.implicitHeight) + verticalPadding * 2)
    radius: height / 2
    color: active
        ? (neutralChrome ? Qt.rgba(1, 1, 1, 0.16) : theme.accentSoft)
        : (pressed
            ? theme.glassTilePressed
            : (hovered ? theme.glassHighlight : customBg))
    border.width: 1
    border.color: active
        ? (neutralChrome ? Qt.rgba(1, 1, 1, 0.32) : theme.accentBorder)
        : (hovered ? Qt.rgba(1, 1, 1, 0.22) : customBorder)
    clip: true

    Behavior on color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }
    Behavior on border.color {
        ColorAnimation { duration: root.motion.hoverDuration; easing.type: root.motion.hoverEasing }
    }

    // Subtle frosted silver top highlight on hover/active
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        opacity: root.active ? 0.70 : (root.hovered ? 0.55 : 0.0)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.14) }
            GradientStop { position: 0.6; color: Qt.rgba(1, 1, 1, 0.03) }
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
                ? (root.neutralChrome ? root.theme.textPrimary : root.theme.primary)
                : (root.hovered ? Qt.lighter(root.accentColor, 1.12) : root.accentColor)
            font.family: root.motion.iconFamily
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
            color: root.hovered || root.active ? "#ffffff" : root.accentColor
            font.family: root.labelFontFamily
            font.pixelSize: root.labelSize
            font.weight: root.active ? Font.Medium : Font.Normal
            font.letterSpacing: -0.1
            horizontalAlignment: root.labelFixedWidth > 0 ? Text.AlignRight : Text.AlignLeft
            verticalAlignment: Text.AlignVCenter
            Layout.preferredWidth: root.labelFixedWidth > 0 ? root.labelFixedWidth : implicitWidth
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
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton) {
                root.secondaryClicked()
            } else {
                root.clicked()
            }
        }
        onWheel: function(wheel) {
            root.wheelScrolled(wheel.angleDelta.y)
        }
    }
}
