// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
import QtQuick 2.15
import org.kde.kirigami as Kirigami

// DTK (deepin tool kit) design tokens.
//
// The launcher paints its whole surface with these fixed DTK colours instead
// of inheriting the user's Plasma/KDE colour scheme (Breeze, Win11, custom
// schemes...), so the UI always reads as a DTK application. Two things still
// come from the system:
//   * light / dark mode  — used only to pick the matching DTK palette;
//   * the accent colour  — resolved from kdeglobals through KdeAccent, the
//     same way the Animated Task Manager reads it, so selections, focus
//     rings and indicators match the panel.
QtObject {
    readonly property int darkType: 2
    readonly property int lightType: 1
    // Light/dark comes from the system colour scheme (not its palette
    // values), so DTK switches to its own dark palette when the system does.
    readonly property bool dark: Kirigami.Theme.backgroundColor.hslLightness < 0.5
    readonly property int themeType: dark ? darkType : lightType

    // Accent: KDE's theme colour, the only colour taken from KDE.
    readonly property color accent: KdeAccent.accent
    readonly property color accentText: "#ffffff"

    // Surfaces (DTK window / base / elevated).
    readonly property color window: dark ? "#1f2023" : "#f7f8fa"
    readonly property color surface: dark ? "#2a2b2f" : "#ffffff"
    readonly property color surfaceAlt: dark ? "#333438" : "#eef0f3"
    readonly property color menuBackground: dark ? "#2c2d31" : "#ffffff"
    readonly property color tooltipBackground: dark ? "#303136" : "#ffffff"

    // Text.
    readonly property color textColor: dark
        ? Qt.rgba(1, 1, 1, 0.90) : Qt.rgba(0, 0, 0, 0.88)
    readonly property color textSecondary: dark
        ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0, 0, 0, 0.56)
    readonly property color textDisabled: dark
        ? Qt.rgba(1, 1, 1, 0.35) : Qt.rgba(0, 0, 0, 0.35)

    // Interaction washes: DTK tints hover/press with the theme accent rather
    // than neutral grey, which is what makes DTK controls feel different from
    // the stock Plasma/Breeze widgets.
    readonly property color hover: Qt.rgba(accent.r, accent.g, accent.b, dark ? 0.18 : 0.10)
    readonly property color pressed: Qt.rgba(accent.r, accent.g, accent.b, dark ? 0.28 : 0.18)
    readonly property color divider: dark
        ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color border: dark
        ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.10)

    // Filled controls (search field): DTK's light input is a soft grey pill
    // that turns white with an accent outline on focus.
    readonly property color fieldFill: dark
        ? Qt.rgba(1, 1, 1, 0.08) : "#eceef1"
    readonly property color fieldFillFocus: dark
        ? Qt.rgba(1, 1, 1, 0.14) : "#ffffff"

    readonly property var palette: Kirigami.Theme
    readonly property QtObject platformTheme: QtObject {
        readonly property int windowRadius: 12
    }
    readonly property QtObject fontManager: QtObject {
        readonly property font t1: applyPointSize(Kirigami.Theme.defaultFont, 24)
        readonly property font t2: applyPointSize(Kirigami.Theme.defaultFont, 20)
        readonly property font t3: applyPointSize(Kirigami.Theme.defaultFont, 18)
        readonly property font t4: applyPointSize(Kirigami.Theme.defaultFont, 16)
        readonly property font t5: applyPointSize(Kirigami.Theme.defaultFont, 14)
        readonly property font t6: applyPointSize(Kirigami.Theme.defaultFont, 13)
        readonly property font t7: applyPointSize(Kirigami.Theme.defaultFont, 12)
        readonly property font t8: applyPointSize(Kirigami.Theme.defaultFont, 11)
        readonly property font t9: applyPointSize(Kirigami.Theme.defaultFont, 10)
        function applyPointSize(f, pt) {
            var result = f
            result.pointSize = pt
            return result
        }
    }
    function makeIconPalette(p) {
        return p
    }
    function toColorType(c) {
        return dark ? darkType : lightType
    }
}
