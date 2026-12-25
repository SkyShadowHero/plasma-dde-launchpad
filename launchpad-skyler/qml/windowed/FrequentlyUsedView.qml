// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import launchpad.compat 1.0 as D
import org.kde.plasma.plasmoid
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Item {
    id: root
    property var model: null
    property int maxCount: 16
    // Height available for the whole section (passed by AnalysisView); when
    // <= 0 pagination is disabled and every item is shown in one page.
    property real availableHeight: 0
    // A fixed card width configured in the applet settings; the column count
    // follows the panel width with no fixed limit per row.
    readonly property real cellWidth: {
        const v = Number(Plasmoid.configuration.cardSize) || 100
        return Math.max(64, Math.min(128, v))
    }
    // Small tolerance: Layout widths can be a fraction short of a whole
    // multiple under HiDPI scaling, which would drop a full column.
    readonly property int columns: Math.max(1, Math.floor((width + 1) / cellWidth))
    readonly property real cardHeight: Math.round(cellWidth * 1.06)
    readonly property real cardStepHeight: cardHeight + Helper.frequentlyUsed.cellPaddingRows
    readonly property real headerHeight: 32 // 30px title row + 2px spacing
    property Item keyTabTarget: freqGrid
    property Item nextKeyTabTarget
    signal folderClicked(string folderId, string folderName, point triggerPosition)
    signal revealItem(Item item)
    property int currentPage: 0
    // Win11-style page slide: the outgoing page is grabbed into a texture
    // that slides out while the incoming page slides in at the same time,
    // both travelling the full grid width with no fade.
    property bool slideRunning: false
    property real pageShift: 0
    property real ghostShift: 0
    property int slideToken: 0

    // ── Drag reorder state ─────────────────────────────────────────────
    property Item dragSource: null
    readonly property int dragIndex: dragSource && dragSource.isPinned ? dragSource.pinIndex : -1
    readonly property int gapIndex: previewIndex >= 0 ? previewIndex : dragIndex
    property int dropIndex: -1
    property int previewIndex: -1
    onDragIndexChanged: if (dragIndex < 0) clearPinPreview()

    implicitHeight: contentColumn.implicitHeight
    height: availableHeight > 0 ? availableHeight : implicitHeight

    // Press-and-drag (or click the dots) flips pages with the mouse. The
    // backdrop sits behind the cards so dragging a pinned card still reorders
    // it; empty space, the header and the gaps around cards swipe the page.
    property real swipeStartX: 0
    property bool swipeDone: false
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onPressed: mouse => {
            root.swipeStartX = mouse.x
            root.swipeDone = false
        }
        onPositionChanged: mouse => {
            if (!pressed || root.swipeDone || root.dragIndex >= 0)
                return
            const dx = mouse.x - root.swipeStartX
            if (Math.abs(dx) < 48)
                return
            root.swipeDone = true
            if (dx < 0)
                root.nextPage()
            else
                root.prevPage()
        }
    }

    CountLimitProxyModel {
        id: freqLimit
        sourceModel: root.model
        maxRowCount: Math.max(root.maxCount, UsagePreferences.pinned.length)
    }

    // Number of rows that fit on one page; extra apps go to further pages
    // (wheel over the grid flips pages) with no pager footer taking space.
    readonly property int totalCount: freqLimit.count
    readonly property int pagerHeight: 18
    readonly property int rowsPerPage: {
        if (root.availableHeight <= 0)
            return Math.max(1, Math.ceil(root.totalCount / Math.max(1, root.columns)))
        // First try filling the whole panel with no pager: when every app
        // fits on one page there is no indicator to reserve room for, so a
        // 4x4 grid can use the last row instead of leaving it empty.
        // Small tolerance lets the last row use the panel's bottom padding
        // (fractional HiDPI sizes / rounded card sizes otherwise dropped a
        // whole row and left it visibly empty).
        const fullRows = Math.max(1, Math.floor((root.availableHeight - root.headerHeight + 6)
                                               / root.cardStepHeight))
        if (root.totalCount <= root.columns * fullRows)
            return fullRows
        // Multiple pages: keep the bottom pager strip clear of the last row.
        return Math.max(1, Math.floor((root.availableHeight - root.headerHeight - root.pagerHeight + 2)
                                     / root.cardStepHeight))
    }
    readonly property int pageSize: Math.max(1, root.columns * root.rowsPerPage)
    readonly property int pageCount: Math.max(1, Math.ceil(root.totalCount / root.pageSize))

    function clampPage() {
        if (root.currentPage >= root.pageCount)
            root.currentPage = root.pageCount - 1
        if (root.currentPage < 0)
            root.currentPage = 0
    }
    onTotalCountChanged: root.clampPage()
    onPageSizeChanged: root.clampPage()
    onColumnsChanged: root.clampPage()

    function nextPage() {
        if (root.currentPage + 1 < root.pageCount)
            root.slideToPage(root.currentPage + 1, true)
    }
    function prevPage() {
        if (root.currentPage > 0)
            root.slideToPage(root.currentPage - 1, false)
    }
    function goToPage(page) {
        const target = Math.max(0, Math.min(root.pageCount - 1, page))
        if (target === root.currentPage)
            return
        root.slideToPage(target, target > root.currentPage)
    }
    // Mirrors Win11's Recent page transition: snapshot the outgoing page,
    // swap in the new page and let both travel together across the grid.
    function slideToPage(target, forward) {
        if (root.slideRunning || target === root.currentPage)
            return
        root.slideRunning = true
        const token = ++root.slideToken
        const distance = Math.max(1, Math.round(freqGrid.width))
        const dir = forward ? 1 : -1
        freqGrid.grabToImage(function(result) {
            if (token !== root.slideToken || !root.slideRunning)
                return
            root.currentPage = target
            slideGhost.source = result ? result.url : ""
            slideGhostLayer.visible = !!result
            slideGhostLayer.shift = 0
            root.ghostShift = -dir * distance
            root.pageShift = dir * distance
            pageSlideAnim.restart()
        })
    }
    function resetPage() {
        pageSlideAnim.stop()
        root.slideToken += 1
        root.slideRunning = false
        root.pageShift = 0
        root.ghostShift = 0
        root.currentPage = 0
        slideGhostLayer.visible = false
        slideGhost.source = ""
    }
    ParallelAnimation {
        id: pageSlideAnim
        NumberAnimation {
            target: root
            property: "pageShift"
            to: 0
            duration: 420
            easing.type: Easing.OutQuint
        }
        NumberAnimation {
            target: slideGhostLayer
            property: "shift"
            to: root.ghostShift
            duration: 420
            easing.type: Easing.OutQuint
        }
        onFinished: {
            root.slideRunning = false
            slideGhostLayer.visible = false
            slideGhost.source = ""
            root.pageShift = 0
            root.ghostShift = 0
        }
    }

    CountLimitProxyModel {
        id: pageSlice
        sourceModel: freqLimit
        rowOffset: root.currentPage * root.pageSize
        maxRowCount: root.pageSize
    }

    // Where the dragged item would be inserted in the current page's order.
    function insertionIndex(point) {
        const p = mapToItem(freqGrid, point.x, point.y)
        const x = p.x
        const y = p.y
        if (dragIndex < 0 || x < 0 || y < 0 || x >= freqGrid.width || y >= freqGrid.height)
            return -1
        const column = Math.floor(x / freqGrid.slotWidth)
        const slot = Math.floor(y / freqGrid.cellStepHeight) * columns + column
        if (column < 0 || column >= columns || slot < 0 || slot >= pageSlice.rowCount())
            return -1
        if (slot === gapIndex)
            return gapIndex
        const targetId = pageSlice.desktopIdAt(slot)
        if (!targetId || targetId === dragSource.appId
                || !UsagePreferences.pinned.includes(targetId))
            return -1
        const before = x - column * freqGrid.slotWidth < root.cellWidth / 2
        return slot + (before ? 0 : 1) - (slot > gapIndex ? 1 : 0)
    }
    function highlightPin(point) {
        const destination = insertionIndex(point)
        if (destination === dropIndex)
            return
        dropIndex = destination
        if (destination >= 0 && destination !== gapIndex) {
            dropPreviewTimer.restart()
        } else {
            dropPreviewTimer.stop()
            if (destination < 0)
                previewIndex = -1
        }
    }
    function clearPinPreview() {
        dropPreviewTimer.stop()
        dropIndex = -1
        previewIndex = -1
    }
    function dropPin(id) {
        if (dropIndex < 0 || dragIndex < 0 || !dragSource || id !== dragSource.appId)
            return false
        const target = pageSlice.desktopIdAt(dropIndex)
        if (!target || target === id || !UsagePreferences.pinned.includes(target))
            return false
        UsagePreferences.movePin(id, target, dropIndex < dragIndex)
        root.dragSource = null
        root.clearPinPreview()
        return true
    }

    // After hovering a slot for a moment, other icons slide aside to open
    // a gap for the dragged card (mirrors the DDE launchpad behaviour).
    Timer {
        id: dropPreviewTimer
        interval: 180
        onTriggered: root.previewIndex = root.dropIndex
    }

    Column {
        id: contentColumn
        width: parent.width
        spacing: 2

        Item {
            width: parent.width
            height: 30
            Label {
                anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                text: i18nc("@title", "Frequently Used")
                font.bold: true
                font.pixelSize: 14
                color: D.ColorSelector.textColor
            }
        }

        WindowedGridViewContainer {
            id: freqGrid
            width: parent.width
            model: pageSlice
            fixedCellWidth: root.cellWidth
            cellHeight: root.cardHeight
            // No fixed column limit: only the cell width range constrains it.
            columns: root.columns
            // Keep the grid height fixed to the page capacity. Deriving it
            // from the current page's item count made it collapse to one row
            // on a short last page, which stretched the slide snapshot.
            rows: root.rowsPerPage
            interactive: false
            // Paging (wheel, drag, indicator) is handled once at the panel
            // level in AnalysisView; leaving the grid's own wheel handler off
            // avoids consuming the wheel without flipping.
            activeGridViewFocusOnTab: true
            transform: Translate { x: root.pageShift }
            delegate: WindowedIconItemDelegate {
                id: freqDelegate
                width: freqGrid.cellWidth
                height: freqGrid.cellStepHeight
                readonly property string appId: model.desktopId
                readonly property bool isPinned: UsagePreferences.pinned.includes(appId)
                readonly property int pinIndex: isPinned ? index : -1
                readonly property int previewSlot: {
                    const from = root.dragIndex
                    const to = root.previewIndex
                    if (from < 0 || to < 0 || pinIndex < 0)
                        return index
                    if (from < index && index <= to)
                        return index - 1
                    if (to <= index && index < from)
                        return index + 1
                    return index
                }
                // Other pinned icons slide into their preview slots while the
                // dragged item opens a gap at its drop position.
                transform: Translate {
                    x: freqGrid.cellInsetX + (freqDelegate.previewSlot % root.columns - index % root.columns) * freqGrid.slotWidth
                    y: (Math.floor(freqDelegate.previewSlot / root.columns) - Math.floor(index / root.columns)) * freqGrid.cellStepHeight
                    // Only animate while a card is actually being dragged; on
                    // the first layout pass the grid width/columns settle and
                    // animating the inset made the first cards visibly shift.
                    Behavior on x {
                        enabled: root.dragIndex >= 0 || root.previewIndex >= 0
                        NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                    }
                    Behavior on y {
                        enabled: root.dragIndex >= 0 || root.previewIndex >= 0
                        NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
                    }
                }
                display: model.display
                description: model.description || model.genericName || ""
                iconSource: model.iconName || "application-x-desktop"
                autoStart: model.autoStart
                // Only pinned cards can be dragged to reorder.
                dndEnabled: isPinned
                Drag.mimeData: {
                    const mime = Helper.generateDragMimeData(appId, true)
                    if (isPinned)
                        mime[Helper.frequentlyUsed.pinMimeType] = appId
                    return mime
                }
                onDragStarted: root.dragSource = freqDelegate
                onDragFinished: {
                    if (root.dragSource === freqDelegate)
                        root.dragSource = null
                    root.clearPinPreview()
                }
                onItemClicked: launcher.launchApp(model.desktopId)
                onMenuTriggered: launcher.showContextMenu(this, model, { isFrequentlyUsedItem: true })
            }
        }
    }

    // Snapshot of the outgoing page, laid over the grid while it slides out.
    // It takes no input so the incoming page underneath stays interactive.
    Item {
        id: slideGhostLayer
        parent: root
        x: contentColumn.x + freqGrid.x
        y: contentColumn.y + freqGrid.y
        width: freqGrid.width
        height: freqGrid.height
        visible: false
        enabled: false
        clip: true
        z: 50
        property real shift: 0
        transform: Translate { x: slideGhostLayer.shift }
        Image {
            id: slideGhost
            anchors.fill: parent
            fillMode: Image.Stretch
            smooth: true
        }
    }

    // Win11-style page dots: small clickable dots with one sliding active
    // pill. The pill is wider and darker, and translates to the new page's
    // dot when the page changes.
    Item {
        id: pager
        visible: root.pageCount > 1
        width: Math.max(1, root.width)
        height: 18
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1
        readonly property int dotWidth: 4
        readonly property int dotSpacing: 6
        readonly property int dotSlot: dotWidth + dotSpacing
        readonly property int pillWidth: 10
        readonly property int dotsWidth: root.pageCount * dotSlot - dotSpacing

        Item {
            id: dots
            width: pager.dotsWidth
            height: 18
            anchors.centerIn: parent

            Row {
                id: dotRow
                anchors.verticalCenter: parent.verticalCenter
                spacing: pager.dotSpacing
                Repeater {
                    model: root.pageCount
                    Item {
                        required property int index
                        width: pager.dotWidth
                        height: 18
                        Rectangle {
                            anchors.centerIn: parent
                            width: pager.dotWidth
                            height: 4
                            radius: 2
                            color: D.ColorSelector.textColor
                            opacity: 0.3
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.goToPage(index)
                        }
                    }
                }
            }

            // The active page is drawn once and slides between the dot
            // positions; the inactive dots stay put underneath.
            Rectangle {
                id: activePill
                width: pager.pillWidth
                height: 4
                radius: 2
                y: (dots.height - height) / 2
                x: root.currentPage * pager.dotSlot
                    - (pager.pillWidth - pager.dotWidth) / 2
                color: D.ColorSelector.textColor
                opacity: 0.9
                Behavior on x {
                    // Matches the grid's page-slide animation.
                    NumberAnimation { duration: 420; easing.type: Easing.OutQuint }
                }
            }
        }
    }
}
