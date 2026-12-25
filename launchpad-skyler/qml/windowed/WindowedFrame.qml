// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQml.Models 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15
import launchpad.compat 1.0 as D
import org.kde.plasma.plasmoid 2.0
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

InputEventItem {
    id: baseLayer
    objectName: "WindowedFrame-BaseLayer"
    inputMethodSource: bottomBar.searchEdit
    visible: true
    focus: true
    property Item initialFocusItem: bottomBar.searchEdit

    function dropOnItem(dragId, dropId, op) {
        ItemArrangementProxyModel.commitDndOperation(dragId, dropId, op)
    }
    function dropOnPage(dragId, dropFolderId, pageNumber) {
        ItemArrangementProxyModel.commitDndOperation(dragId, dropFolderId, ItemArrangementProxyModel.DndJoin, pageNumber)
    }

    Shortcut {
        context: Qt.ApplicationShortcut
        sequences: [StandardKey.HelpContents, "F1"]
        onActivated: LauncherController.showHelp()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: baseLayer.focus = true
    }

    SideBar {
        id: sideBar
        objectName: "SideBar"
        width: 32
        anchors {
            left: parent.left
            top: parent.top
            bottom: parent.bottom
            topMargin: 10
            leftMargin: 4
        }
        nextKeyTabTarget: bottomBar.keyTabTarget
        onSwitchToFreeSort: freeSort => appList.resetViewState()
    }

    Rectangle {
        id: rowLineControl
        width: Helper.windowed.splitLineWidth
        anchors {
            left: sideBar.right
            top: baseLayer.top
            bottom: bottomBar.top
            leftMargin: 4
        }
        color: D.DTK.divider
    }

    RowLayout {
        id: appArea
        anchors {
            left: sideBar.right
            top: parent.top
            right: parent.right
            bottom: bottomBar.top
            topMargin: 10
            leftMargin: 4
            rightMargin: 1
        }
        spacing: 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }

        AppList {
            id: appList
            objectName: "AppList"
            Layout.preferredWidth: 220
            Layout.fillHeight: true
            nextKeyTabTarget: sideBar.keyTabTarget
            onFreeSortViewFolderClicked: (folderId, folderName, triggerPosition) =>
                baseLayer.openFolder(folderId, folderName, baseLayer.mapFromItem(appList, triggerPosition))
        }

        Loader {
            id: appGridLoader
            property Item keyTabTarget: appGridLoader.item ? appGridLoader.item.keyTabTarget : null
            Component {
                id: analysisViewCom
                AnalysisView {
                    objectName: "Component_AnalysisView"
                    onFolderClicked: (id, name, pt) => baseLayer.openFolder(id, name, mapToItem(baseLayer, pt))
                    nextKeyTabTarget: appList.keyTabTarget
                }
            }
            Component {
                id: searchResultViewCom
                SearchResultView {
                    objectName: "Component_SearchResultView"
                    nextKeyTabTarget: appList.keyTabTarget
                }
            }
            Layout.fillHeight: true
            // Fill whatever width the window gives the usage panel so the
            // grid can fit as many fixed-width cells as there is room for;
            // rightPanelWidth is the minimum/default width, adjustable in the
            // applet settings.
            Layout.fillWidth: true
            readonly property real panelWidth: {
                const v = Number(Plasmoid.configuration.rightPanelWidth) || 600
                return Math.max(320, Math.min(900, v))
            }
            Layout.preferredWidth: panelWidth
            // The panel itself may shrink down to 320px; rightPanelWidth is
            // only its default/preferred width, not a hard minimum.
            Layout.minimumWidth: 320
            Layout.maximumWidth: 100000
            Layout.alignment: Qt.AlignTop
            sourceComponent: bottomBar.searchEdit.text === "" ? analysisViewCom : searchResultViewCom
        }
    }

    BottomBar {
        id: bottomBar
        objectName: "BottomBar"
        // Keep the bottom bar at a fixed height regardless of window resize.
        height: 50
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        nextKeyTabTarget: appGridLoader.keyTabTarget
    }

    Rectangle {
        height: Helper.windowed.splitLineWidth
        anchors {
            left: baseLayer.left
            right: baseLayer.right
            bottom: bottomBar.top
        }
        color: D.DTK.divider
    }

    FolderGridViewPopup {
        id: folderGridViewPopup
        objectName: "FolderGridViewPopup_2"
        width: Math.round(370 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        height: Math.round(330 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        folderNameFont: LauncherController.adjustFontWeight(D.DTK.fontManager.t6, Font.Bold)
        centerPosition: Qt.point(curPointX, curPointY)
        property int startPointX: 0
        property int startPointY: 0
        readonly property point endPoint: Qt.point(parent.width / 2, parent.height / 2)
        property int curPointX: 0
        property int curPointY: 0
        onVisibleChanged: if (!visible) appArea.opacity = 1
        enter: Transition {
            ParallelAnimation {
                NumberAnimation { duration: 200; properties: "scale"; from: 0.1; to: 1; easing.type: Easing.OutQuad }
                NumberAnimation { duration: 200; properties: "curPointX"; from: folderGridViewPopup.startPointX; to: folderGridViewPopup.endPoint.x; easing.type: Easing.OutQuad }
                NumberAnimation { duration: 200; properties: "curPointY"; from: folderGridViewPopup.startPointY; to: folderGridViewPopup.endPoint.y; easing.type: Easing.OutQuad }
            }
        }
        exit: Transition {
            ParallelAnimation {
                NumberAnimation { duration: 200; properties: "scale"; from: 1; to: 0.1; easing.type: Easing.InQuad }
                NumberAnimation { duration: 200; properties: "curPointX"; from: folderGridViewPopup.endPoint.x; to: folderGridViewPopup.startPointX; easing.type: Easing.InQuad }
                NumberAnimation { duration: 200; properties: "curPointY"; from: folderGridViewPopup.endPoint.y; to: folderGridViewPopup.startPointY; easing.type: Easing.InQuad }
            }
        }
    }

    Keys.forwardTo: [bottomBar.searchEdit]
    Keys.onPressed: event => {
        if (bottomBar.searchEdit.focus || baseLayer.focus) {
            switch (event.key) {
            case Qt.Key_Up:
            case Qt.Key_Down:
                if (bottomBar.searchEdit.text !== ""
                        && appGridLoader.item
                        && typeof appGridLoader.item.moveSelection === "function") {
                    // Keep typing focus in the search box; just move the
                    // selected search result with the arrow keys.
                    appGridLoader.item.moveSelection(0, event.key === Qt.Key_Down ? 1 : -1)
                    event.accepted = true
                } else if (appGridLoader.item && appGridLoader.item.keyTabTarget) {
                    appGridLoader.item.keyTabTarget.forceActiveFocus()
                }
                return
            case Qt.Key_Enter:
            case Qt.Key_Return:
                if (bottomBar.searchEdit.text !== "")
                    appGridLoader.item.launchCurrentItem()
                else if (appGridLoader.item)
                    appGridLoader.item.forceActiveFocus()
            }
        }
    }
    Keys.onEscapePressed: {
        if (!DebugHelper.avoidHideWindow)
            LauncherController.visible = false
    }
    onInputReceived: text => {
        if (bottomBar.searchEdit.text !== "" || bottomBar.searchEdit.focus !== true) {
            bottomBar.searchEdit.text = text
            bottomBar.searchEdit.focus = true
        }
    }
    Connections {
        target: bottomBar.searchEdit
        function onNavigationRequested(dx, dy) {
            const item = appGridLoader.item
            if (bottomBar.searchEdit.text !== "" && item
                    && typeof item.moveSelection === "function")
                item.moveSelection(dx, dy)
        }
    }

    Component.onCompleted: appList.resetViewState()

    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (LauncherController.visible) {
                if (LauncherController.currentFrame === "WindowedFrame") {
                    baseLayer.forceActiveFocus()
                    // Start with the search box focused so typing works right
                    // away without clicking it first.
                    Qt.callLater(function() {
                        if (LauncherController.visible)
                            bottomBar.searchEdit.forceActiveFocus()
                    })
                }
                return
            }
            bottomBar.searchEdit.text = ""
            baseLayer.focus = true
            appList.resetViewState()
            folderGridViewPopup.close()
        }
    }

    function openFolder(folderId, folderName, point) {
        folderGridViewPopup.startPointX = point.x
        folderGridViewPopup.startPointY = point.y
        folderGridViewPopup.currentFolderId = Number(folderId)
        folderGridViewPopup.folderName = folderName
        folderGridViewPopup.open()
        appArea.opacity = 0.1
    }
}
