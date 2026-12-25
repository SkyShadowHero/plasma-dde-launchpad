// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15

Image {
    id: icon
    property string name: ""
    property int theme: DTK.dark ? 2 : 1
    property var iconPalette: null
    property bool selected: false
    fillMode: Image.PreserveAspectFit
    asynchronous: true
    sourceSize: Qt.size(32, 32)
    source: name === "" ? "" : ("image://launchpad-icon/" + name
                                + (theme === 2 || selected ? "?dark" : ""))
}
