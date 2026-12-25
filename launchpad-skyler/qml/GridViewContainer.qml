// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQml.Models 2.15
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

FocusScope {
    id: root
    visible: true

    property alias model: gridView.model
    property alias delegate: gridView.delegate
    property alias placeholderIcon: placeholderIcon.name
    property alias placeholderIconSize: placeholderIcon.sourceSize.width
    property alias placeholderText: placeholderLabel.text
    property alias interactive: gridView.interactive
    property alias padding: item.anchors.margins
    property alias gridViewFocus: gridView.focus
    property alias gridViewClip: gridView.clip
    property ScrollBar vScrollBar
    property bool activeGridViewFocusOnTab: false
    property bool alwaysShowHighlighted: false
    property Transition itemMove
    required property int columns
    required property int rows
    property real paddingColumns: 0
    property alias cellHeight: item.cellHeight
    property alias cellWidth: item.cellWidth

    property alias currentIndex: gridView.currentIndex
    readonly property alias currentItem: gridView.currentItem
    readonly property alias gridViewWidth: gridView.width
    readonly property bool isWindowedMode: LauncherController.currentFrame === "WindowedFrame"

    function setPreviousPageSwitch(state) {
        gridView.currentIndex = state ? gridView.count - 1 : 0
    }
    function itemAt(x, y) {
        const p = mapToItem(gridView, x, y)
        return gridView.itemAt(p.x, p.y)
    }
    function indexAt(x, y) {
        const p = mapToItem(gridView, x, y)
        return gridView.indexAt(p.x, p.y)
    }

    Item {
        id: item
        anchors.fill: parent
        property int cellHeight: root.rows === 0
            ? (width / (root.columns + root.paddingColumns * 2))
            : Math.min(width / (root.columns + root.paddingColumns * 2), height / root.rows)
        property int cellWidth: cellHeight

        Rectangle {
            anchors.centerIn: parent
            width: root.objectName === "folderGridViewContainer"
                ? item.cellWidth * root.columns + root.paddingColumns * Math.max(0, root.columns - 1) + root.paddingColumns
                : item.cellWidth * root.columns
            height: root.objectName === "folderGridViewContainer"
                ? item.cellHeight * root.rows + root.paddingColumns * Math.max(0, root.rows - 1)
                : (root.rows === 0 ? parent.height : item.cellHeight * root.rows)
            color: "transparent"

            GridView {
                id: gridView
                objectName: "GridView"
                ScrollBar.vertical: root.vScrollBar
                anchors.fill: parent
                clip: true
                highlightFollowsCurrentItem: true
                keyNavigationEnabled: true
                highlightMoveDuration: 100
                activeFocusOnTab: focus ? root.activeGridViewFocusOnTab : false
                focus: count > 0
                cellHeight: item.cellHeight
                cellWidth: item.cellWidth

                TapHandler {
                    onTapped: LauncherController.visible = false
                }

                highlight: Item {
                    D.FocusBoxBorder {
                        anchors { fill: parent; margins: 5 }
                        radius: root.isWindowedMode ? 8 : 18
                        visible: gridView.activeFocus
                    }
                    Rectangle {
                        anchors { fill: parent; margins: 5 }
                        radius: 18
                        color: Qt.rgba(1, 1, 1, 0.2)
                        visible: root.alwaysShowHighlighted
                    }
                }
                displaced: root.itemMove
                move: root.itemMove
                moveDisplaced: root.itemMove

                // Fullscreen search results: same wheel feel as the windowed
                // launcher's views. Normal pages are non-interactive, so the
                // background page-flip wheel handling keeps working.
                D.FastWheelHandler {
                    target: root.interactive ? gridView : null
                }
            }
        }

        ColumnLayout {
            visible: placeholderLabel.text !== "" && gridView.count <= 0
            anchors.centerIn: parent
            D.DciIcon {
                id: placeholderIcon
                visible: name !== ""
                sourceSize { width: 128; height: width }
            }
            Label {
                id: placeholderLabel
                Layout.alignment: Qt.AlignCenter
                color: D.ColorSelector.textColor
            }
        }
    }
}
