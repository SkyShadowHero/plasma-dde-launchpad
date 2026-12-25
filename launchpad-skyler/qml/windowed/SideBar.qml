// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQml.Models 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15
import Qt.labs.platform 1.0
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

ColumnLayout {
    id: root
    spacing: 10

    property bool isFreeSort: CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.FreeCategory
    property Item keyTabTarget: title
    property Item nextKeyTabTarget

    signal switchToFreeSort(bool freeSort)

    function categorizedIcon(categoryType) {
        switch (Number(categoryType)) {
        case CategorizedSortProxyModel.DDECategory: return "classify"
        case CategorizedSortProxyModel.Alphabetary: return "name"
        default: return "arrange"
        }
    }

    Component {
        id: categorizedCom
        D.Menu {
            objectName: "CategorizedMenu"
            D.MenuItem {
                objectName: "FreeSorting"
                text: i18nc("@action:inmenu", "Free sorting")
                icon.name: categorizedIcon("freeSort")
                useBundledIcon: true
                checked: root.isFreeSort
                onTriggered: {
                    root.isFreeSort = true
                    root.switchToFreeSort(true)
                    CategorizedSortProxyModel.categoryType = CategorizedSortProxyModel.FreeCategory
                }
            }
            D.MenuItem {
                objectName: "SortByCategory"
                text: i18nc("@action:inmenu", "Sort by category")
                icon.name: categorizedIcon(CategorizedSortProxyModel.DDECategory)
                useBundledIcon: true
                checked: CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.DDECategory
                onTriggered: {
                    root.isFreeSort = false
                    root.switchToFreeSort(false)
                    CategorizedSortProxyModel.categoryType = CategorizedSortProxyModel.DDECategory
                }
            }
            D.MenuItem {
                objectName: "SortByName"
                text: i18nc("@action:inmenu", "Sort by name")
                icon.name: categorizedIcon(CategorizedSortProxyModel.Alphabetary)
                useBundledIcon: true
                checked: CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.Alphabetary
                onTriggered: {
                    root.isFreeSort = false
                    root.switchToFreeSort(false)
                    CategorizedSortProxyModel.categoryType = CategorizedSortProxyModel.Alphabetary
                }
            }
            Connections {
                target: LauncherController
                function onVisibleChanged(visible) { if (!visible) close() }
            }
        }
    }

    D.ToolButton {
        id: title
        objectName: "Title"
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 32
        implicitHeight: 40
        topPadding: 5
        bottomPadding: 3
        ToolTip.visible: sortHover.hovered
        ToolTip.delay: 500
        ToolTip.text: i18nc("@info:tooltip", "Sorting Mode")
        HoverHandler { id: sortHover }
        contentItem: ColumnLayout {
            spacing: 2
            D.DciIcon {
                sourceSize: Qt.size(16, 16)
                name: root.isFreeSort ? categorizedIcon("freeSort") : categorizedIcon(CategorizedSortProxyModel.categoryType)
                Layout.alignment: Qt.AlignHCenter
                smooth: false
            }
            D.DciIcon {
                name: "arrow"
                sourceSize: Qt.size(12, 12)
                Layout.alignment: Qt.AlignHCenter
                smooth: false
            }
        }
        background: WindowedItemBackground { button: title }
        onClicked: {
            const menu = categorizedCom.createObject(this)
            menu.popup(title, 0, title.height + 4)
        }
        KeyNavigation.down: computer
        KeyNavigation.up: setting
        KeyNavigation.tab: root.nextKeyTabTarget
    }

    Item { Layout.fillHeight: true }

    component SideBarButton: D.ActionButton {
        id: btn
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 32
        implicitHeight: 30
        leftPadding: 4
        rightPadding: 4
        topPadding: 0
        bottomPadding: 0
        focusPolicy: Qt.NoFocus
        icon.width: 16
        icon.height: 16
        ToolTip.visible: hovered
        ToolTip.delay: 500
        background: WindowedItemBackground { button: btn; radius: 6 }
    }

    SideBarButton {
        id: computer
        icon.name: "computer-symbolic"
        ToolTip.text: i18nc("@info:tooltip", "Home")
        KeyNavigation.down: images
        KeyNavigation.up: title
        onClicked: DesktopIntegration.showFolder(StandardPaths.HomeLocation)
    }
    SideBarButton {
        id: images
        icon.name: "folder-pictures-symbolic"
        ToolTip.text: i18nc("@info:tooltip", "Pictures")
        KeyNavigation.down: documents
        KeyNavigation.up: computer
        onClicked: DesktopIntegration.showFolder(StandardPaths.PicturesLocation)
    }
    SideBarButton {
        id: documents
        icon.name: "folder-documents-symbolic"
        ToolTip.text: i18nc("@info:tooltip", "Documents")
        KeyNavigation.down: desktop
        KeyNavigation.up: images
        onClicked: DesktopIntegration.showFolder(StandardPaths.DocumentsLocation)
    }
    SideBarButton {
        id: desktop
        icon.name: "user-desktop-symbolic"
        ToolTip.text: i18nc("@info:tooltip", "Desktop")
        KeyNavigation.down: setting
        KeyNavigation.up: documents
        onClicked: DesktopIntegration.showFolder(StandardPaths.DesktopLocation)
    }
    SideBarButton {
        id: setting
        icon.name: "launcher_setting"
        ToolTip.text: i18nc("@info:tooltip", "Control Center")
        KeyNavigation.down: title
        KeyNavigation.up: desktop
        onClicked: DesktopIntegration.openSystemSettings()
    }

    Item { Layout.fillHeight: true }
    Item { height: title.height; Layout.bottomMargin: 10 }
}
