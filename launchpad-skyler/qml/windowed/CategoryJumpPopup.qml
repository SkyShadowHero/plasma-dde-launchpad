// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

// Quick category chooser in the same soft-glass popup as the other menus.
D.Menu {
    id: root
    signal categoryClicked(int index)
    property var _rowPool: []
    expandDirection: -1

    Component {
        id: rowComp
        D.MenuItem {
            property var categoryData: null
            onTriggered: {
                if (categoryData)
                    root.categoryClicked(categoryData.index)
            }
        }
    }

    function openAt(anchorItem) {
        if (!anchorItem)
            return
        const win = root.Window.window
        if (win && win.contentItem && root.parent !== win.contentItem)
            root.parent = win.contentItem
        const p = anchorItem.mapToItem(null, 0, 0)
        root.anchorX = p.x + anchorItem.width
        root.anchorY = p.y + anchorItem.height + 4
        let backdrop = null
        let node = anchorItem
        while (node) {
            if (node.objectName === "LauncherBleedItem") {
                backdrop = node
                break
            }
            node = node.parent
        }
        root.backdropItem = backdrop
        rebuildRows()
        root.open()
    }

    function rebuildRows() {
        const cats = AppsModel.categoriesWithApps()
        const rows = []
        for (let i = 0; i < cats.length; ++i) {
            let it = i < root._rowPool.length ? root._rowPool[i] : null
            if (!it) {
                it = rowComp.createObject(root)
                root._rowPool.push(it)
            }
            const cat = cats[i]
            it.categoryData = cat
            it.text = cat.name
            it.icon.name = cat.icon || ""
            it.visible = true
            rows.push(it)
        }
        for (let j = rows.length; j < root._rowPool.length; ++j)
            root._rowPool[j].visible = false
        root._rows = rows
        root._attachRows()
    }
}
