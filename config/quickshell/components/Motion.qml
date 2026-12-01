import QtQuick

// Centralized animation timing, geometry, and mac-inspired typography tokens.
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

    readonly property var _availableFonts: Qt.fontFamilies()

    function pickFont(candidates, fallback) {
        for (let i = 0; i < candidates.length; i++) {
            if (_availableFonts.indexOf(candidates[i]) !== -1) {
                return candidates[i]
            }
        }
        return fallback
    }

    // Proportional UI sans-serif: SF Pro if legitimately installed -> Inter -> Noto Sans
    readonly property string fontFamily: pickFont(
        ["SF Pro Display", "SF Pro Text", "SF Pro", "Inter", "Noto Sans", "Adwaita Sans"],
        "sans-serif"
    )
    // Technical / numeric / monospace font
    readonly property string monoFamily: pickFont(
        ["JetBrainsMono Nerd Font", "JetBrains Mono", "Noto Sans Mono"],
        "monospace"
    )
    // Dedicated Nerd Font family for crisp, centered UI glyphs
    readonly property string iconFamily: pickFont(
        ["JetBrainsMono Nerd Font", "Symbols Nerd Font Mono", "JetBrainsMono NF", "Iosevka Nerd Font"],
        "monospace"
    )

    readonly property int pillHeight: 38
    readonly property int pillRadius: 19
    readonly property int islandRadius: 24
    readonly property int cardRadius: 14
    readonly property int controlRadius: 10
}
