// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

Button {
    id: btn
    background: Rectangle {
        radius: 8
        color: btn.pressed ? "#c9302c" : (btn.hovered ? "#d9534f" : "#d93834")
    }
    contentItem: Label {
        text: btn.text
        color: "white"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
