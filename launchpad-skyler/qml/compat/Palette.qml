// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15

QtObject {
    id: root
    readonly property int commonColor: 0
    readonly property int crystalColor: 1

    property QtObject normal: QtObject {
        property color common: "transparent"
        property color crystal: "transparent"
    }
    property QtObject normalDark: QtObject {
        property color common: "transparent"
        property color crystal: "transparent"
    }
    property QtObject hovered: QtObject {
        property color common: "transparent"
        property color crystal: "transparent"
    }
    property QtObject hoveredDark: QtObject {
        property color common: "transparent"
        property color crystal: "transparent"
    }
    property bool hoveredState: false
    property int family: commonColor

    readonly property color color: {
        var state = hoveredState ? (DTK.dark ? hoveredDark : hovered)
                                 : (DTK.dark ? normalDark : normal)
        return family === crystalColor
            ? (Qt.colorEqual(state.crystal, "transparent") ? state.common : state.crystal)
            : (Qt.colorEqual(state.common, "transparent") ? state.crystal : state.common)
    }
}
