// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

pragma Singleton
import QtQuick 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

QtObject {
    property QtObject windowed: QtObject {
        property int topMargin: 11
        property int splitLineWidth: 1
        property int bottomBarMargins: 10
        property int maxViewRows: 4
        property int doubleRowMaxFontSize: 12
        property int listItemHeight: 44
    }
    property QtObject fullscreen: QtObject {
        property int doubleRowMaxFontSize: 14
    }
    property QtObject frequentlyUsed: QtObject {
        readonly property string pinMimeType: "text/x-dde-launcher-pin"
        property int leftMargin: 10
        property int rightMargin: 10
        property int cellPaddingColumns: 14
        property int cellPaddingRows: 6
    }

    property D.Palette itemBackground: D.Palette {
        normal: QtObject {
            property color common: "transparent"
            property color crystal: "transparent"
        }
        hovered: QtObject {
            property color common: Qt.rgba(0, 0, 0, 0.08)
            property color crystal: Qt.rgba(0, 0, 0, 0.08)
        }
        hoveredDark: QtObject {
            property color common: Qt.rgba(1, 1, 1, 0.1)
            property color crystal: Qt.rgba(1, 1, 1, 0.1)
        }
    }

    function generateDragMimeData(desktopId, dockOnly = false) {
        let mime = {}
        if (!dockOnly) {
            mime["text/x-dde-launcher-dnd-desktopId"] = desktopId
        }
        if (!DesktopIntegration.appIsDummyPackage(desktopId)) {
            mime["text/x-dde-dock-dnd-appid"] = desktopId
            mime["text/x-dde-dock-dnd-source"] = "launcher"
        }
        return mime
    }
}
