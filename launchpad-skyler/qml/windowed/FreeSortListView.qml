// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQml.Models 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Item {
    id: root
    property Item keyTabTarget: freeListView
    signal freeSortViewFolderClicked(string folderId, string folderName, point triggerPosition)
    readonly property int rowHeight: Helper.windowed.listItemHeight
    property bool dragging: false
    property int dragFromIndex: -1
    property string dragDesktopId: ""
    property string dragDisplay: ""
    property string dragIconName: ""
    property int dropIndex: -1
    property bool dropAfter: false
    // Insertion slot in the list with the dragged item removed. Delegates
    // between the source and this slot slide aside to preview the reorder.
    property int previewInsertSlot: -1
    property real dragPointerX: 0
    property real dragPointerY: 0

    function resetViewState() {
        cancelDrag()
        freeListView.positionViewAtBeginning()
        freeListView.currentIndex = -1
    }

    function startDrag(index, desktopId, display, iconName, itemType) {
        dragging = true
        dragFromIndex = index
        dragDesktopId = desktopId
        dragDisplay = display
        dragIconName = iconName || (itemType === ItemArrangementProxyModel.FolderItemType
                                    ? "folder" : "application-x-desktop")
        dropIndex = -1
        dropAfter = false
        previewInsertSlot = index
    }
    function updateDrop(viewportX, viewportY) {
        dragPointerX = viewportX
        dragPointerY = viewportY
        if (!dragging)
            return
        const count = freeListView.count
        if (count <= 0) {
            dropIndex = -1
            return
        }
        const rowHeight = root.rowHeight
        const contentPos = freeListView.contentY + viewportY
        let idx = Math.floor(contentPos / rowHeight)
        idx = Math.max(0, Math.min(count - 1, idx))
        dropAfter = contentPos - idx * rowHeight > rowHeight / 2
        // Insertion slot in the full list, converted to a slot in the list
        // with the dragged item removed.
        const rawSlot = idx + (dropAfter ? 1 : 0)
        previewInsertSlot = rawSlot > dragFromIndex ? rawSlot - 1 : rawSlot
        // Dropping on the dragged row itself is not a move.
        dropIndex = idx === dragFromIndex ? -1 : idx
    }
    function finishDrag() {
        if (!dragging)
            return
        const dragId = dragDesktopId
        const idx = dropIndex
        const after = dropAfter
        cancelDrag()
        if (dragId === "" || idx < 0)
            return
        const target = freeListView.itemAtIndex(idx)
        if (!target || !target.itemId)
            return
        ItemArrangementProxyModel.commitDndOperation(
                    dragId, target.itemId,
                    after ? ItemArrangementProxyModel.DndAppend
                          : ItemArrangementProxyModel.DndPrepend)
    }
    function cancelDrag() {
        dragging = false
        dragFromIndex = -1
        dragDesktopId = ""
        dragDisplay = ""
        dragIconName = ""
        dropIndex = -1
        dropAfter = false
        previewInsertSlot = -1
    }

    FreeSortProxyModel {
        id: freeProxy
        sourceModel: MultipageSortFilterProxyModel {
            sourceModel: ItemArrangementProxyModel
            filterOnlyMode: true
            pageId: 0
            folderId: 0
        }
    }

    ListView {
        id: freeListView
        anchors.fill: parent
        anchors.rightMargin: 6
        model: freeProxy
        clip: true
        cacheBuffer: 800
        // The delegate owns the drag once a row is held; prevent the
        // Flickable from stealing upward drags as normal scrolling.
        interactive: !root.dragging
        boundsBehavior: Flickable.StopAtBounds
        focus: true
        keyNavigationEnabled: true
        delegate: ItemDelegate {
            id: freeDelegate
            width: freeListView.width
            height: root.rowHeight
            rightPadding: 12
            leftPadding: 12
            readonly property string itemId: model.desktopId
            readonly property int previewDelta: {
                if (!root.dragging || index === root.dragFromIndex
                        || root.previewInsertSlot < 0)
                    return 0
                const slot = root.previewInsertSlot
                if (slot > root.dragFromIndex
                        && index > root.dragFromIndex && index <= slot)
                    return -root.rowHeight
                if (slot < root.dragFromIndex
                        && index >= slot && index < root.dragFromIndex)
                    return root.rowHeight
                return 0
            }
            opacity: root.dragging && index === root.dragFromIndex ? 0 : 1.0
            Behavior on opacity {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
            transform: Translate {
                y: freeDelegate.previewDelta
                Behavior on y {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }
            }
            contentItem: RowLayout {
                spacing: 10
                Loader {
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    sourceComponent: model.itemType === ItemArrangementProxyModel.FolderItemType ? folderThumb : appThumb
                    Component {
                        id: appThumb
                        D.DciIcon { width: 24; height: 24; sourceSize: Qt.size(24, 24); name: model.iconName || "application-x-desktop" }
                    }
                    Component {
                        id: folderThumb
                        Image {
                            width: 24
                            height: 24
                            source: (folderIcons && folderIcons.length > 0)
                                ? ("image://folder-icon/" + folderIcons.slice(0, 4).join(":")) : ""
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    text: model.display
                    color: D.ColorSelector.textColor
                    elide: Text.ElideRight
                    font.pixelSize: 14
                }
            }
            background: WindowedItemBackground { button: freeDelegate }
            AppToolTip {
                visible: freeDelegate.hovered && !root.dragging && model.display.length > 0
                title: model.display
                description: model.description || model.genericName || ""
            }
            Rectangle {
                visible: root.dragging && root.dropIndex === index
                x: 8
                width: parent.width - 16
                height: 2
                radius: 1
                y: root.dropAfter ? parent.height - 2 : 0
                color: D.DTK.accent
                z: 10
            }
            MouseArea {
                id: dragArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                preventStealing: root.dragging
                pressAndHoldInterval: 400
                property bool longPressed: false
                onPressed: longPressed = false
                onPressAndHold: {
                    longPressed = true
                    root.startDrag(index, model.desktopId, model.display,
                                   model.iconName, model.itemType)
                    const vp = dragArea.mapToItem(freeListView, dragArea.mouseX, dragArea.mouseY)
                    root.updateDrop(vp.x, vp.y)
                }
                onPositionChanged: mouse => {
                    if (!root.dragging)
                        return
                    const vp = dragArea.mapToItem(freeListView, mouse.x, mouse.y)
                    root.updateDrop(vp.x, vp.y)
                }
                onReleased: {
                    if (root.dragging)
                        root.finishDrag()
                }
                onCanceled: {
                    if (root.dragging)
                        root.cancelDrag()
                }
                onClicked: mouse => {
                    if (longPressed) {
                        longPressed = false
                        return
                    }
                    if (model.itemType === ItemArrangementProxyModel.FolderItemType) {
                        const triggerPos = dragArea.mapToItem(root, mouse.x, mouse.y)
                        root.freeSortViewFolderClicked(model.folderIdNumber, model.display, triggerPos)
                    } else {
                        launcher.launchApp(model.desktopId)
                    }
                }
            }
            MouseArea {
                id: rightClickArea
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: {
                    const pt = rightClickArea.mapToItem(launcherWindow.contentItem, mouseX, mouseY)
                    launcher.showContextMenu(freeDelegate, model, { anchorX: pt.x, anchorY: pt.y })
                }
            }
        }
        // Same wheel feel as Animated-plasma-task's Win11StartMenu: Kirigami's
        // event-filtering handler scrolls the Flickable with smooth animation
        // and touchpad inertia instead of the sticky hand-rolled glide.
        D.FastWheelHandler {
            target: freeListView
        }

        // Auto-scroll while dragging near the top/bottom edge.
        Timer {
            interval: 16
            repeat: true
            running: root.dragging
            onTriggered: {
                const edge = 36
                let delta = 0
                if (root.dragPointerY < edge)
                    delta = -Math.max(4, (edge - root.dragPointerY) / 3)
                else if (root.dragPointerY > freeListView.height - edge)
                    delta = Math.max(4, (root.dragPointerY - (freeListView.height - edge)) / 3)
                if (delta === 0)
                    return
                const maxY = Math.max(0, freeListView.contentHeight - freeListView.height)
                freeListView.contentY = Math.max(0, Math.min(maxY, freeListView.contentY + delta))
                root.updateDrop(root.dragPointerX, root.dragPointerY)
            }
        }
    }

    // Floating copy of the row under the pointer while reordering.
    Rectangle {
        id: dragGhost
        visible: root.dragging
        z: 1000
        x: 0
        y: Math.max(0, Math.min(freeListView.height - height,
                                root.dragPointerY - height / 2))
        width: freeListView.width
        height: Helper.windowed.listItemHeight
        radius: 8
        color: D.DTK.dark ? Qt.rgba(0.18, 0.18, 0.20, 0.96)
                          : Qt.rgba(1, 1, 1, 0.97)
        border.width: 1
        border.color: D.DTK.accent
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            spacing: 10
            D.DciIcon {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                sourceSize: Qt.size(24, 24)
                name: root.dragIconName || "application-x-desktop"
            }
            Label {
                Layout.fillWidth: true
                text: root.dragDisplay
                color: D.ColorSelector.textColor
                elide: Text.ElideRight
                font.pixelSize: 14
            }
        }
    }

    D.Win11ScrollBar {
        id: freeScrollBar
        flickable: freeListView
        anchors {
            top: freeListView.top
            bottom: freeListView.bottom
            right: parent.right
            topMargin: 4
            bottomMargin: 4
            rightMargin: 3
        }
    }
}
