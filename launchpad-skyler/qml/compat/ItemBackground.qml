// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15

Rectangle {
    id: bg
    property Item button: null
    color: (button && button.pressed) ? DTK.pressed
         : (button && button.hovered) ? DTK.hover
         : "transparent"
    radius: 8
}
