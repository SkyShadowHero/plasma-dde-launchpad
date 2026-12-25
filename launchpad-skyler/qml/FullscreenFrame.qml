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
import "windowed" as WindowedLaunchpad
import plasma.applet.org.kde.plasma.launchpad.skyler

InputEventItem {
    id: baseLayer
    anchors.fill: parent
    objectName: "FullscreenFrame-InputEventItem"
    inputMethodSource: searchEdit

    property real iconScaleFactor: DesktopIntegration.iconScaleFactor
    Behavior on iconScaleFactor {
        NumberAnimation { duration: 200; easing.type: Easing.OutQuad }
    }

    function dropOnItem(dragId, dropId, op) {
        ItemArrangementProxyModel.commitDndOperation(dragId, dropId, op)
    }
    function dropOnPage(dragId, dropFolderId, pageNumber) {
        ItemArrangementProxyModel.commitDndOperation(dragId, dropFolderId, ItemArrangementProxyModel.DndJoin, pageNumber)
    }
    function decrementPageIndex(pages) {
        if (pages.currentIndex > 0)
            pages.decrementCurrentIndex()
        launcher.closeContextMenu()
    }
    function incrementPageIndex(pages) {
        if (pages.currentIndex < pages.count - 1)
            pages.incrementCurrentIndex()
        launcher.closeContextMenu()
    }
    function increaseIconScale() {
        if (DesktopIntegration.iconScaleFactor < 1.0)
            DesktopIntegration.iconScaleFactor = Math.min(DesktopIntegration.iconScaleFactor + 0.1, 1.0)
    }
    function decreaseIconScale() {
        if (DesktopIntegration.iconScaleFactor > 0.5)
            DesktopIntegration.iconScaleFactor = Math.max(DesktopIntegration.iconScaleFactor - 0.1, 0.5)
    }

    Label {
        id: dndItem
        visible: DebugHelper.qtDebugEnabled
        text: "DnD DEBUG"
        property string currentlyDraggedId: ""
        property string currentlyDraggedIconName: ""
        property bool mergeAnimPending: false
        property string mergeAnimTargetIcon: ""
        property string mergeAnimTargetIcon2: ""
        property real mergeAnimStartX: 0
        property real mergeAnimStartY: 0
        property real mergeSize: 0
        signal dragEnded()
        Drag.dragType: Drag.Automatic
        Drag.onActiveChanged: {
            if (Drag.active) {
                text = "Dragging " + currentlyDraggedId
            } else {
                currentlyDraggedId = ""
                currentlyDraggedIconName = ""
                dragEnded()
            }
        }
    }

    Control {
        id: mainLayer
        anchors.fill: parent
        focus: true
        objectName: "FullscreenFrame-BaseLayer"

        readonly property bool isHorizontalDock: DesktopIntegration.dockPosition === Qt.UpArrow || DesktopIntegration.dockPosition === Qt.DownArrow
        readonly property int dockSpacing: DesktopIntegration.dockSpacing
        leftPadding: DesktopIntegration.dockPosition === Qt.LeftArrow ? dockSpacing : 0
        rightPadding: DesktopIntegration.dockPosition === Qt.RightArrow ? dockSpacing : 0
        topPadding: (DesktopIntegration.dockPosition === Qt.UpArrow ? dockSpacing : 0) + 20
        bottomPadding: (DesktopIntegration.dockPosition === Qt.DownArrow ? dockSpacing : 0) + 20

        Shortcut {
            context: Qt.ApplicationShortcut
            sequences: [StandardKey.HelpContents, "F1"]
            onActivated: LauncherController.showHelp()
        }
        Shortcut {
            context: Qt.ApplicationShortcut
            sequences: ["Ctrl++", "Ctrl+="]
            onActivated: baseLayer.increaseIconScale()
        }
        Shortcut {
            context: Qt.ApplicationShortcut
            sequences: ["Ctrl+-"]
            onActivated: baseLayer.decreaseIconScale()
        }

        // The Plasma popup window already paints its own theme background;
        // do not draw a wallpaper or dim overlay on top of it. Only keep the
        // interaction layer (click empty area to close, wheel to page).
        background: MouseArea {
            scrollGestureEnabled: false
            enabled: !folderGridViewPopup.visible
            onClicked: {
                if (!DebugHelper.avoidHideWindow)
                    LauncherController.visible = false
            }
            onWheel: wheel => {
                if (wheel.modifiers & Qt.ControlModifier) {
                    if (wheel.angleDelta.y > 0) baseLayer.increaseIconScale()
                    else if (wheel.angleDelta.y < 0) baseLayer.decreaseIconScale()
                    return
                }
                if (flipPageDelay.running) return
                let delta = wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
                if (delta > 0) {
                    flipPageDelay.start()
                    baseLayer.decrementPageIndex(listviewPage)
                } else if (delta < 0) {
                    flipPageDelay.start()
                    baseLayer.incrementPageIndex(listviewPage)
                }
            }
        }

        Timer { id: flipPageDelay; interval: 400; repeat: false }

        contentItem: ColumnLayout {
            Control {
                Layout.fillWidth: true
                leftPadding: 20
                rightPadding: 20
                contentItem: Rectangle {
                    id: fullscreenHeader
                    implicitHeight: exitFullscreenBtn.height
                    opacity: folderGridViewPopup.visible ? 0.4 : 1
                    color: "transparent"

                    D.ToolButton {
                        id: exitFullscreenBtn
                        objectName: "ExitFullscreenBtn"
                        Accessible.name: "Exit fullscreen"
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        icon.name: "launcher_exit_fullscreen"
                        icon.color: D.ColorSelector.textColor
                        ToolTip.visible: hovered
                        ToolTip.delay: 500
                        ToolTip.text: i18nc("@info:tooltip", "Window Mode")
                        onClicked: {
                            searchEdit.text = ""
                            LauncherController.setCurrentFrameToWindowedFrame()
                        }
                    }

                    PageIndicator {
                        id: indicator
                        objectName: "Indicator"
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        visible: count > 1
                        count: searchResultGridViewContainer.visible ? 1 : listviewPage.count
                        currentIndex: searchResultGridViewContainer.visible ? 0 : listviewPage.currentIndex
                        interactive: true
                        spacing: 10
                        delegate: Rectangle {
                            width: 8
                            height: 8
                            radius: width / 2
                            color: D.ColorSelector.textColor
                            opacity: index === indicator.currentIndex ? 0.9 : 0.3
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ItemsPageModel {
                    id: itemPageModel
                    sourceModel: ItemArrangementProxyModel
                }

                ListView {
                    id: listviewPage
                    objectName: "ListviewPage"
                    anchors.fill: parent
                    snapMode: ListView.SnapOneItem
                    orientation: ListView.Horizontal
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: 200
                    highlightMoveVelocity: -1
                    cacheBuffer: width * 2
                    focus: true
                    visible: searchEdit.text === ""
                    interactive: !folderGridViewPopup.visible && dndItem.currentlyDraggedId === ""
                    currentIndex: indicator.currentIndex
                    model: itemPageModel

                    delegate: FocusScope {
                        id: listItem
                        width: listviewPage.width
                        height: listviewPage.height
                        property int viewIndex: index

                        SortProxyModel {
                            id: proxyModel
                            sourceModel: MultipageSortFilterProxyModel {
                                filterOnlyMode: true
                                sourceModel: ItemArrangementProxyModel
                                pageId: listItem.viewIndex
                                folderId: 0
                            }
                            sortRole: ItemArrangementProxyModel.IndexInPageRole
                        }

                        GridViewContainer {
                            id: gridViewContainer
                            objectName: "gridViewContainer"
                            anchors.fill: parent
                            rows: 4
                            columns: 8
                            paddingColumns: 0.5
                            model: proxyModel
                            padding: 10
                            interactive: false
                            focus: true
                            opacity: folderGridViewPopup.visible ? 0.2 : 1
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }

                            delegate: DropArea {
                                Keys.forwardTo: [iconItemDelegate]
                                property bool isDragHover: false
                                width: gridViewContainer.cellWidth
                                height: gridViewContainer.cellHeight
                                onEntered: drag => {
                                    if (folderGridViewPopup.opened)
                                        folderGridViewPopup.close()
                                    const dragId = drag.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                                    if (dragId !== model.desktopId)
                                        isDragHover = true
                                    dndDropEnterTimer.dragId = dragId
                                    dndDropEnterTimer.restart()
                                }
                                onExited: {
                                    isDragHover = false
                                    dndDropEnterTimer.stop()
                                    dndDropEnterTimer.dragId = ""
                                }
                                onDropped: drop => {
                                    isDragHover = false
                                    dndDropEnterTimer.stop()
                                    const dragId = drop.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                                    let op = 0
                                    const sidePadding = width / 4
                                    if (drop.x < sidePadding) op = -1
                                    else if (drop.x > width - sidePadding) op = 1
                                    baseLayer.dropOnItem(dragId, model.desktopId, op)
                                    proxyModel.sort(0)
                                }
                                Timer {
                                    id: dndDropEnterTimer
                                    interval: 400
                                    property string dragId: ""
                                    onTriggered: {
                                        if (dragId === "") return
                                        let op = 0
                                        if (drag.x < width / 4) op = -1
                                        else if (drag.x > width - width / 4) op = 1
                                        if (op === 0) { restart(); return }
                                        baseLayer.dropOnItem(dragId, model.desktopId, op)
                                        proxyModel.sort(0)
                                    }
                                }
                                IconItemDelegate {
                                    id: iconItemDelegate
                                    anchors { fill: parent; margins: 5 }
                                    enabled: !folderGridViewPopup.visible
                                    dndEnabled: !folderGridViewPopup.opened
                                    isDragHover: parent.isDragHover
                                    Drag.mimeData: Helper.generateDragMimeData(model.desktopId)
                                    opacity: dndItem.currentlyDraggedId !== model.desktopId ? 1 : 0
                                    iconSource: (iconName && iconName !== "") ? iconName : "application-x-desktop"
                                    icons: folderIcons
                                    iconScaleFactor: baseLayer.iconScaleFactor
                                    onItemClicked: launcher.launchApp(model.desktopId)
                                    onFolderClicked: {
                                        const idNum = Number(model.desktopId.replace("internal/folders/", ""))
                                        const itemPos = mapToItem(baseLayer, x, y)
                                        folderGridViewPopup.currentFolderId = idNum
                                        folderGridViewPopup.startPointX = itemPos.x + width / 2
                                        folderGridViewPopup.startPointY = itemPos.y + height / 2
                                        folderGridViewPopup.folderName = model.display
                                        folderGridViewPopup.open()
                                    }
                                    onMenuTriggered: {
                                        launcher.showContextMenu(this, model)
                                        mainLayer.focus = true
                                    }
                                }
                            }
                        }
                    }
                }

                DelegateModel {
                    id: delegateSearchResultModel
                    model: SearchFilterProxyModel
                    delegate: IconItemDelegate {
                        iconSource: iconName
                        width: searchResultGridViewContainer.cellWidth
                        height: searchResultGridViewContainer.cellHeight
                        iconScaleFactor: baseLayer.iconScaleFactor
                        onItemClicked: launcher.launchApp(desktopId)
                        onMenuTriggered: launcher.showContextMenu(this, model)
                    }
                }

                GridViewContainer {
                    id: searchResultGridViewContainer
                    objectName: "SearchResultGridViewContainer"
                    anchors.fill: parent
                    visible: searchEdit.text !== ""
                    alwaysShowHighlighted: true
                    rows: 4
                    columns: 8
                    paddingColumns: 0.5
                    placeholderIcon: "search_no_result"
                    placeholderText: i18nc("@info", "No search results")
                    placeholderIconSize: 256
                    model: delegateSearchResultModel
                    padding: 10
                    interactive: true
                    vScrollBar: D.ScrollBar {
                        visible: parent.model.count > 32
                    }
                }
            }

            D.SearchEdit {
                id: searchEdit
                objectName: "FullscreenSearchEdit"
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: Math.min(parent.width / 2, 280)
                opacity: folderGridViewPopup.visible ? 0.4 : 1
                placeholder: i18nc("@info:placeholder", "Search")
                onTextChanged: {
                    searchEdit.focus = true
                    SearchFilterProxyModel.setFilterRegularExpression(text.trim())
                    SearchFilterProxyModel.invalidate()
                    if (searchResultGridViewContainer.visible && delegateSearchResultModel.count > 0)
                        searchResultGridViewContainer.currentIndex = 0
                }
                Keys.onReturnPressed: {
                    if (searchEdit.text === "")
                        listviewPage.focus = true
                    else if (searchResultGridViewContainer.currentItem)
                        searchResultGridViewContainer.currentItem.itemClicked()
                }
                KeyNavigation.up: searchEdit.text === "" ? listviewPage : searchResultGridViewContainer
                KeyNavigation.down: KeyNavigation.up
            }
        }

        FolderGridViewPopup {
            id: folderGridViewPopup
            objectName: "FolderGridViewPopup"
            cs: searchResultGridViewContainer.cellHeight
            centerPosition: Qt.point(curPointX, curPointY)
            property int startPointX: 0
            property int startPointY: 0
            readonly property point endPoint: Qt.point((mainLayer.width - mainLayer.rightPadding + mainLayer.leftPadding) / 2,
                                                       (mainLayer.height - mainLayer.bottomPadding + mainLayer.topPadding) / 2)
            property int curPointX: 0
            property int curPointY: 0
            enter: Transition {
                ParallelAnimation {
                    NumberAnimation { duration: 200; properties: "scale"; from: 0.2; to: 1; easing.type: Easing.OutQuad }
                    NumberAnimation { duration: 200; properties: "curPointX"; from: folderGridViewPopup.startPointX; to: folderGridViewPopup.endPoint.x; easing.type: Easing.OutQuad }
                    NumberAnimation { duration: 200; properties: "curPointY"; from: folderGridViewPopup.startPointY; to: folderGridViewPopup.endPoint.y; easing.type: Easing.OutQuad }
                }
            }
            exit: Transition {
                ParallelAnimation {
                    NumberAnimation { duration: 200; properties: "scale"; from: 1; to: 0.2; easing.type: Easing.InQuad }
                    NumberAnimation { duration: 200; properties: "curPointX"; from: folderGridViewPopup.endPoint.x; to: folderGridViewPopup.startPointX; easing.type: Easing.InQuad }
                    NumberAnimation { duration: 200; properties: "curPointY"; from: folderGridViewPopup.endPoint.y; to: folderGridViewPopup.startPointY; easing.type: Easing.InQuad }
                }
            }
        }

        Keys.forwardTo: [searchEdit]
        Keys.onEscapePressed: {
            if (folderGridViewPopup.visible)
                folderGridViewPopup.close()
            else if (!DebugHelper.avoidHideWindow)
                LauncherController.visible = false
        }
    }

    onInputReceived: text => {
        if (searchEdit.text !== "" || searchEdit.focus !== true) {
            searchEdit.text = text
            searchEdit.focus = true
        }
    }

    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (LauncherController.visible) {
                if (LauncherController.currentFrame === "FullscreenFrame")
                    mainLayer.forceActiveFocus()
                return
            }
            searchEdit.text = ""
            if (folderGridViewPopup.visible)
                folderGridViewPopup.close()
            mainLayer.focus = true
        }
        function onCurrentFrameChanged() {
            if (LauncherController.currentFrame === "FullscreenFrame")
                listviewPage.currentIndex = 0
        }
    }
}
