// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import plasma.applet.org.kde.plasma.launchpad.skyler

Item {
    id: root
    property var attachedItem: parent
    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: "red"
        visible: DebugHelper.itemBoundingEnabled
    }
}
