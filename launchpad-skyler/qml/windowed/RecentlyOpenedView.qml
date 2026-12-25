// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import org.kde.plasma.plasmoid
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Item {
    id: root
    property var model: null
    property alias count: countProxy.count
    property alias visibleModel: countProxy
    property Item keyTabTarget: recentGrid
    property Item nextKeyTabTarget
    signal revealItem(Item item)
    // Same configurable card width as Frequently Used; the row holds as many
    // apps as fit in the configured panel width.
    readonly property real cellWidth: {
        const v = Number(Plasmoid.configuration.cardSize) || 100
        return Math.max(64, Math.min(128, v))
    }
    readonly property int columns: Math.max(1, Math.floor((width + 1) / cellWidth))
    implicitHeight: contentColumn.implicitHeight
    height: implicitHeight

    CountLimitProxyModel {
        id: countProxy
        sourceModel: root.model
        maxRowCount: root.columns
    }

    Column {
        id: contentColumn
        width: parent.width
        spacing: 4
        Item {
            width: parent.width
            height: 30
            Label {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: i18nc("@title", "Recently Opened")
                font.bold: true
                font.pixelSize: 14
                color: D.ColorSelector.textColor
            }
        }
        WindowedGridViewContainer {
            id: recentGrid
            width: parent.width
            fixedCellWidth: root.cellWidth
            cellHeight: Math.round(root.cellWidth * 1.06)
            model: countProxy
            columns: root.columns
            rows: 1
            interactive: false
            delegate: WindowedIconItemDelegate {
                width: recentGrid.cellWidth
                height: recentGrid.cellStepHeight
                display: model.display
                description: model.description || model.genericName || ""
                iconSource: model.iconName || "application-x-desktop"
                autoStart: model.autoStart
                Drag.mimeData: Helper.generateDragMimeData(model.desktopId, true)
                onItemClicked: launcher.launchApp(model.desktopId)
                onMenuTriggered: launcher.showContextMenu(this, model, { isRecentItem: true })
            }
        }
    }
}
