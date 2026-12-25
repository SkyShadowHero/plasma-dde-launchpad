// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

// Compact DDE-style tool button. All glyphs come from the bundled DDE icon
// set via the launcher image provider instead of the Plasma icon theme.
ToolButton {
    id: btn
    flat: true
    hoverEnabled: true
    font.pixelSize: 13
    leftPadding: 6
    rightPadding: 6
    topPadding: 4
    bottomPadding: 4
    implicitWidth: Math.max(30, contentItem.implicitWidth + leftPadding + rightPadding)
    implicitHeight: 30

    contentItem: Item {
        implicitWidth: Math.max(iconImg.visible ? iconImg.width : 0,
                                textLabel.visible ? textLabel.implicitWidth : 0)
        implicitHeight: Math.max(iconImg.visible ? iconImg.height : 0,
                                 textLabel.visible ? textLabel.implicitHeight : 0)

        DciIcon {
            id: iconImg
            anchors.centerIn: parent
            visible: btn.icon.name !== ""
            name: btn.icon.name
            width: btn.icon.width > 0 ? btn.icon.width : 16
            height: btn.icon.height > 0 ? btn.icon.height : 16
            sourceSize: Qt.size(width, height)
            readonly property real preferredWidth: width
            readonly property real preferredHeight: height
        }
        Label {
            id: textLabel
            anchors.centerIn: parent
            visible: btn.text !== ""
            text: btn.text
            color: DTK.textColor
            font: btn.font
        }
    }
    background: ItemBackground {
        button: btn
        radius: 6
    }
}
