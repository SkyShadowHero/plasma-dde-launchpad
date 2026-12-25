// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQml.Models 2.15
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

FocusScope {
    id: root
    visible: true

    property alias count: gridView.count
    property alias model: gridView.model
    property alias delegate: gridView.delegate
    property alias interactive: gridView.interactive
    property alias gridViewFocus: gridView.focus
    property bool alwaysShowHighlighted: false
    property alias gridViewClip: gridView.clip
    property bool activeGridViewFocusOnTab: false
    property int columns: 4
    property int rows: Math.max(1, Math.min(Math.ceil(count * 1.0 / columns), Helper.windowed.maxViewRows))
    property real paddingColumns: Helper.frequentlyUsed.cellPaddingColumns
    property real paddingRows: Helper.frequentlyUsed.cellPaddingRows
    property real cellHeight: 98
    // When > 0 the cell width is fixed instead of stretching to fill the width.
    property real fixedCellWidth: 0
    // Search view enables an overlay Win11 scrollbar and wheel scrolling.
    property bool scrollable: false
    // Frequently Used enables wheel page flipping instead.
    property bool wheelPaging: false
    signal wheelPageRequested(int direction)
    readonly property real cellStepHeight: cellHeight + paddingRows
    // Card width stays fixed. Remaining width is split evenly between all
    // gaps, including the outer left and right margins, so both outer margins
    // are equal and every gap matches them as the panel is resized.
    readonly property real uniformGap: fixedCellWidth > 0
        ? Math.max(0, (width - Math.max(1, columns) * fixedCellWidth) / (Math.max(1, columns) + 1))
        : 0
    readonly property real cellInsetX: uniformGap
    readonly property real slotWidth: fixedCellWidth > 0
        ? fixedCellWidth + uniformGap
        : Math.max(1, width / Math.max(1, columns))
    readonly property real cellWidth: fixedCellWidth > 0
                                        ? fixedCellWidth
                                        : slotWidth
    property Transition itemMove

    readonly property alias currentItem: gridView.currentItem
    readonly property alias gridViewWidth: gridView.width
    property alias highlight: gridView.highlight
    property alias currentIndex: gridView.currentIndex

    implicitWidth: width
    implicitHeight: rows * cellStepHeight

    function itemAt(x, y) {
        const p = mapToItem(gridView, x, y)
        return gridView.itemAt(p.x, p.y)
    }
    function itemAtIndex(index) { return gridView.itemAtIndex(index) }
    function indexAt(x, y) {
        const p = mapToItem(gridView, x, y)
        return gridView.indexAt(p.x, p.y)
    }
    function ensureCurrentVisible() {
        if (gridView.currentIndex >= 0)
            gridView.positionViewAtIndex(gridView.currentIndex, GridView.Contain)
    }

    GridView {
        id: gridView
        objectName: "GridView_2"
        // Full panel width: cards stay fixed-width and left-aligned in their
        // column slots, so the extra width becomes even spacing between
        // columns and Frequently Used / Recently Opened line up together.
        anchors.fill: parent
        clip: true
        interactive: root.interactive
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: true
        highlightMoveDuration: 100
        keyNavigationEnabled: true
        activeFocusOnTab: focus ? root.activeGridViewFocusOnTab : false
        focus: count > 0
        cellHeight: root.cellStepHeight
        cellWidth: root.slotWidth
        displaced: root.itemMove
        move: root.itemMove
        moveDisplaced: root.itemMove

        highlight: Item {
            // Delegates are shifted right by cellInsetX inside their slots;
            // shift the highlight by the same amount or the selection mask
            // sits a few pixels to the left of the tile.
            transform: Translate { x: root.cellInsetX }
            D.FocusBoxBorder {
                anchors { fill: parent; margins: 5 }
                radius: 8
                visible: gridView.activeFocus
            }
            Rectangle {
                // Match the delegate's hover background exactly (full cell,
                // 10px radius) so the selected mask and the hover mask look
                // the same instead of having two different shapes.
                anchors.fill: parent
                radius: 10
                color: D.DTK.hover
                // Search results keep the current item visibly selected even
                // while the search field still owns the keyboard focus.
                visible: root.alwaysShowHighlighted && gridView.currentIndex >= 0
            }
        }

        WheelHandler {
            id: gridWheel
            enabled: root.wheelPaging
            acceptedModifiers: Qt.KeyboardModifierMask
            property real lastFlip: 0
            onWheel: event => {
                const dx = event.pixelDelta.x
                const dy = event.pixelDelta.y
                const ax = event.angleDelta.x
                const ay = event.angleDelta.y
                let step = 0
                if (Math.abs(dx) + Math.abs(ax) > Math.abs(dy) + Math.abs(ay)) {
                    const horizontal = Math.abs(dx) >= Math.abs(ax) ? dx : ax
                    if (horizontal !== 0)
                        step = horizontal > 0 ? 1 : -1
                } else {
                    const vertical = Math.abs(dy) >= Math.abs(ay) ? dy : ay
                    if (vertical !== 0)
                        step = vertical < 0 ? 1 : -1
                }
                if (step === 0)
                    return
                const now = Date.now()
                if (now - lastFlip < 110) {
                    event.accepted = true
                    return
                }
                lastFlip = now
                root.wheelPageRequested(step)
                event.accepted = true
            }
        }

        // Search results scroll with the same Kirigami wheel feel as the
        // left-hand All Apps list (target is null when paging is in use).
        D.FastWheelHandler {
            target: root.scrollable ? gridView : null
        }
    }

    D.Win11ScrollBar {
        id: gridScrollBar
        active: root.scrollable
        flickable: gridView
        anchors {
            top: gridView.top
            bottom: gridView.bottom
            right: gridView.right
            topMargin: 4
            bottomMargin: 4
            rightMargin: 2
        }
    }
}
