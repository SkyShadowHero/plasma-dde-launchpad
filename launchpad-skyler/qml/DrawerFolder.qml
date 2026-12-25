// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

Control {
    id: root
    default property alias content: viewport.children
    property int radius: 12
    background: Rectangle {
        color: Qt.rgba(0.15, 0.15, 0.18, 0.9)
        radius: root.radius
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.15)
    }
    Item {
        id: viewport
        anchors.fill: parent
        clip: true
    }
}
