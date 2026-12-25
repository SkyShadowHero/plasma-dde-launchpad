// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import launchpad.compat 1.0 as D

Rectangle {
    id: bg
    property Item button: null
    color: (button && button.pressed) ? D.DTK.pressed
         : (button && button.hovered) ? D.DTK.hover
         : "transparent"
    radius: 8
}
