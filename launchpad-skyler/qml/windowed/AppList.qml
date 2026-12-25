// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Item {
    id: root
    property Item keyTabTarget: categorizedList.visible ? categorizedList.keyTabTarget : freeSortList.keyTabTarget
    property Item nextKeyTabTarget
    signal freeSortViewFolderClicked(string folderId, string folderName, point triggerPosition)

    function resetViewState() {
        categorizedList.resetViewState()
        freeSortList.resetViewState()
    }

    // Keep both views instantiated to avoid ~120ms rebuild on mode switch.
    AppListView {
        id: categorizedList
        objectName: "AppListView"
        anchors.fill: parent
        visible: CategorizedSortProxyModel.categoryType !== CategorizedSortProxyModel.FreeCategory
        nextKeyTabTarget: root.nextKeyTabTarget
    }
    FreeSortListView {
        id: freeSortList
        objectName: "FreeSortListView"
        anchors.fill: parent
        visible: CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.FreeCategory
        onFreeSortViewFolderClicked: (id, name, pos) => root.freeSortViewFolderClicked(id, name, pos)
    }
}
