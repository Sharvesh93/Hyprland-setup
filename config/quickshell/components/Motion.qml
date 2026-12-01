import QtQuick

// Centralized animation timing, geometry, and typography tokens.
QtObject {
    id: motion

    readonly property int expandDuration: 190
    readonly property int collapseDuration: 165
    readonly property int hoverDuration: 140
    readonly property int colorDuration: 180
    readonly property int contentFadeDuration: 145

    readonly property int expandEasing: Easing.OutCubic
    readonly property int collapseEasing: Easing.InOutCubic
    readonly property int hoverEasing: Easing.OutQuad

    readonly property string fontFamily: "Iosevka Nerd Font"
    readonly property int pillHeight: 38
    readonly property int pillRadius: 19
    readonly property int islandRadius: 24
    readonly property int cardRadius: 14
    readonly property int controlRadius: 10
}
