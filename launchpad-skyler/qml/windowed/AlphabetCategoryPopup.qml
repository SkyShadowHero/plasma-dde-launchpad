// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

// The letter jump grid uses the same Miuix soft-glass popup, placement and
// animations as the app context menu and power menu.
D.Menu {
    id: root
    signal categoryClicked(string character)
    readonly property int cellSize: 32
    readonly property int columns: 5
    contentMinWidth: columns * cellSize + 12
    contentMaxWidth: columns * cellSize + 12
    // Like the old compact letter panel, open to the left of the button.
    expandDirection: -1
    // Letters that actually exist in the current A-Z list. The rest stay in
    // the grid for its stable shape, but are dimmed and inert.
    property var usedLetters: []

    function refreshUsedLetters() {
        const used = {}
        const rows = CategorizedSortProxyModel.rowCount()
        for (let i = 0; i < rows; ++i) {
            const letter = String(CategorizedSortProxyModel.sectionLetterForRow(i)).toUpperCase()
            used[letter] = true
        }
        root.usedLetters = Object.keys(used)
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
        // The popup itself is reparented to the window content item, so find
        // the launcher surface starting from the anchor (which is still in
        // the windowed frame's item hierarchy).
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
        root.refreshUsedLetters()
        root.open()
    }

    // D.Menu collects children that look like menu rows; this item exposes
    // the same triggered signal so it is laid out as the single menu row.
    Item {
        id: gridRow
        signal triggered()
        readonly property var sections: CategorizedSortProxyModel.alphabetarySections()
        readonly property int rowCount: Math.ceil(Math.max(1, sections.length) / root.columns)
        implicitWidth: root.columns * root.cellSize
        implicitHeight: rowCount * root.cellSize
        height: implicitHeight

        Grid {
            columns: root.columns
            spacing: 0
            anchors.centerIn: parent
            Repeater {
                model: gridRow.sections
                Item {
                    width: root.cellSize
                    height: root.cellSize
                    readonly property bool available: root.usedLetters.indexOf(modelData) !== -1
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 6
                        color: available && mouse.containsMouse ? D.DTK.hover : "transparent"
                    }
                    Label {
                        anchors.centerIn: parent
                        text: modelData
                        font.pixelSize: 14
                        color: D.ColorSelector.textColor
                        opacity: available ? 1 : 0.32
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        enabled: available
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.categoryClicked(modelData)
                            gridRow.triggered()
                        }
                    }
                }
            }
        }
    }
}
