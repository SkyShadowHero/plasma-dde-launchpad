// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import org.kde.plasma.plasmoid
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Item {
    id: root
    property Item keyTabTarget: resultGrid
    property Item nextKeyTabTarget
    readonly property real cardSize: {
        const v = Number(Plasmoid.configuration.cardSize) || 100
        return Math.max(64, Math.min(128, v))
    }
    readonly property int columns: Math.max(1, Math.floor((width + 1) / cardSize))

    function launchCurrentItem() {
        if (resultGrid.currentItem)
            resultGrid.currentItem.itemClicked()
    }
    // Arrow keys move the selection while the search field keeps focus, so
    // typing can continue without clicking the field again. Navigation wraps
    // so all four directions always move from any starting item.
    function moveSelection(dx, dy) {
        if (resultGrid.count <= 0)
            return
        const count = resultGrid.count
        const cols = Math.max(1, resultGrid.columns)
        let idx = resultGrid.currentIndex < 0 ? 0 : resultGrid.currentIndex
        if (dx !== 0) {
            idx = (idx + dx + count) % count
        } else if (dy !== 0) {
            const col = idx % cols
            const next = idx + dy * cols
            if (next >= 0 && next < count) {
                idx = next
            } else if (dy > 0) {
                // Down from the last row wraps to the same column in row 0.
                idx = col < count ? col : count - 1
            } else {
                // Up from the first row wraps to the last row, same column.
                const lastRow = Math.ceil(count / cols) - 1
                idx = Math.min(count - 1, lastRow * cols + col)
            }
        }
        resultGrid.currentIndex = idx
        resultGrid.ensureCurrentVisible()
    }

    Label {
        id: title
        anchors {
            left: parent.left
            top: parent.top
            leftMargin: 12
            topMargin: 4
        }
        text: i18nc("@title", "All Apps")
        font.bold: true
        font.pixelSize: 14
        color: D.ColorSelector.textColor
    }

    WindowedGridViewContainer {
        id: resultGrid
        anchors {
            left: parent.left
            right: parent.right
            top: title.bottom
            bottom: parent.bottom
            leftMargin: 2
            rightMargin: 6
            topMargin: 4
        }
        model: SearchFilterProxyModel
        interactive: true
        alwaysShowHighlighted: true
        activeGridViewFocusOnTab: true
        fixedCellWidth: root.cardSize
        cellHeight: Math.round(root.cardSize * 1.06)
        rows: Math.max(1, Math.ceil(resultGrid.count / Math.max(1, root.columns)))
        columns: root.columns
        paddingColumns: Helper.frequentlyUsed.cellPaddingColumns
        paddingRows: Helper.frequentlyUsed.cellPaddingRows
        scrollable: true
        delegate: WindowedIconItemDelegate {
            width: resultGrid.cellWidth
            height: resultGrid.cellStepHeight
            transform: Translate { x: resultGrid.cellInsetX }
            display: model.display
            description: model.description || model.genericName || ""
            iconSource: model.iconName || "application-x-desktop"
            autoStart: model.autoStart
            onItemClicked: launcher.launchApp(model.desktopId)
            onMenuTriggered: launcher.showContextMenu(this, model)
        }
    }

    // A new query should always start with the first result selected, so the
    // selection mask is visible while typing.
    Connections {
        target: SearchFilterProxyModel
        function onCountChanged() {
            resultGrid.currentIndex = resultGrid.count > 0 ? 0 : -1
        }
    }
    Component.onCompleted: {
        if (resultGrid.count > 0)
            resultGrid.currentIndex = 0
    }

    Column {
        visible: SearchFilterProxyModel.count === 0
        anchors.centerIn: parent
        spacing: 8
        D.DciIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "search_no_result"
            sourceSize: Qt.size(128, 128)
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            text: i18nc("@info", "No search results")
            color: D.ColorSelector.textColor
        }
    }
}
