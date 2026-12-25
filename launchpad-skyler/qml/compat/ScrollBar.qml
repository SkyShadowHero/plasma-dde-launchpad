// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

// Thin DDE-style scrollbar: a 2px rounded handle, no track, 8px layout slot.
ScrollBar {
    id: sb
    width: 8
    padding: 3
    minimumSize: 0.08
    contentItem: Rectangle {
        implicitWidth: 2
        implicitHeight: 2
        radius: 1
        color: DTK.textColor
        opacity: sb.pressed ? 0.8 : ((sb.active || sb.hovered) ? 0.65 : 0.4)
    }
    background: Item {}
}
