// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
pragma Singleton
import QtQuick 2.15

// DTK palette bridge: every view reads its colours through this singleton so
// the launcher keeps its own DTK look instead of the user's KDE colour scheme.
QtObject {
    readonly property int commonColor: 0
    readonly property int crystalColor: 1

    readonly property color textColor: DTK.textColor
    readonly property color secondaryTextColor: DTK.textSecondary
    readonly property color backgroundColor: DTK.hover
    readonly property color surfaceColor: DTK.surface
    readonly property color windowColor: DTK.window
    readonly property color dividerColor: DTK.divider
    readonly property color accentColor: DTK.accent
    readonly property color iconPalette: textColor
}
