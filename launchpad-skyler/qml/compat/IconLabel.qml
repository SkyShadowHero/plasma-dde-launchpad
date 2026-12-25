// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

Row {
    id: label
    readonly property int iconBesideText: 0
    readonly property int iconOnly: 1
    readonly property int textOnly: 2
    property int display: iconBesideText
    property alias text: textLabel.text
    property alias icon: iconLabel
    spacing: 6
    DciIcon {
        id: iconLabel
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        visible: label.display !== label.textOnly
    }
    Label {
        id: textLabel
        anchors.verticalCenter: parent.verticalCenter
        visible: label.display !== label.iconOnly
    }
}
