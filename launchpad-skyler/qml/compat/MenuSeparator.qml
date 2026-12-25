// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

// Miuix divider: 1px hairline inset from the card edges.
MenuSeparator {
    id: sep
    implicitHeight: 9
    padding: 0
    contentItem: Rectangle {
        implicitWidth: 180
        implicitHeight: 1
        x: 14
        width: Math.max(1, (parent ? parent.width : 180) - 28)
        color: DTK.divider
    }
    background: Item {}
}
