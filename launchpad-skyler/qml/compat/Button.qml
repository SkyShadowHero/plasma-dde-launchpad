// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

Button {
    id: btn
    implicitHeight: 30
    padding: 8
    font.pixelSize: 13
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    background: Rectangle {
        radius: 8
        color: btn.pressed ? DTK.pressed
             : btn.hovered ? DTK.hover : "transparent"
        border.width: 1
        border.color: btn.visualFocus ? DTK.accent : "transparent"
    }
}
