// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

Control {
    id: root
    hoverEnabled: true
    property alias iconSource: icon.name
    property string display: ""
    property string description: ""
    property bool autoStart: false
    property bool dndEnabled: false
    signal itemClicked()
    signal menuTriggered()
    signal dragStarted()
    signal dragFinished()

    Drag.dragType: Drag.Automatic
    Drag.active: dragArea.drag.active
    Drag.onDragStarted: root.dragStarted()
    Drag.onDragFinished: {
        root.Drag.imageSource = ""
        root.dragFinished()
    }

    contentItem: Item {
        id: contentRoot

        readonly property real horizontalInset: Math.max(10, Math.round(width * 0.12))
        readonly property real columnWidth: Math.max(1, width - horizontalInset)
        readonly property real iconSize: Math.round(Math.min(
            columnWidth * 0.54, height * 0.52))
        readonly property real columnSpacing: Math.max(4, Math.round(columnWidth * 0.06))

        // Measure a single-line label so the icon's vertical position stays
        // the same for every card. When a title wraps, only the label grows
        // downward instead of shifting the whole icon + text block upward.
        Text {
            id: singleLineMeasure
            visible: false
            text: "Ag"
            font: cardLabel.font
            lineHeight: cardLabel.lineHeight
            lineHeightMode: cardLabel.lineHeightMode
        }

        // Centre the icon + one-line label block vertically, leave an even
        // horizontal inset so long Chinese titles never touch the card edges,
        // and let an extra label line extend below it.
        Column {
            id: cardColumn
            x: Math.round((parent.width - width) / 2)
            y: Math.round((parent.height - (contentRoot.iconSize
                                            + contentRoot.columnSpacing
                                            + singleLineMeasure.implicitHeight)) / 2)
            width: contentRoot.columnWidth
            spacing: contentRoot.columnSpacing

            Item {
                width: contentRoot.iconSize
                height: contentRoot.iconSize
                anchors.horizontalCenter: parent.horizontalCenter

                D.DciIcon {
                    id: icon
                    anchors.fill: parent
                    sourceSize: Qt.size(256, 256)
                    smooth: true
                    mipmap: true
                }
                D.DciIcon {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    name: "emblem_autostart"
                    visible: root.autoStart
                    sourceSize: Qt.size(20, 20)
                    width: 20
                    height: 20
                }
            }

            Label {
                id: cardLabel
                width: parent.width
                text: root.display
                color: D.ColorSelector.textColor
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.WordWrap
                font.pixelSize: 12
                lineHeight: 1.05
            }
        }
    }
    background: WindowedItemBackground {
        button: root
        radius: 10
    }

    // The whole card is clickable and draggable (not only the icon area).
    MouseArea {
        id: dragArea
        anchors.fill: parent
        z: 100
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        // Dummy target: the delegate itself must stay in the grid layout while
        // the platform drag carries its mime data.
        Item { id: dragDummy }
        drag.target: root.dndEnabled ? dragDummy : null
        drag.threshold: 4
        onPressed: mouse => {
            if (mouse.button === Qt.LeftButton && root.dndEnabled) {
                root.Drag.hotSpot = mapToItem(root, Qt.point(mouse.x, mouse.y))
                // Grab the card so the drag cursor carries a snapshot of it.
                root.grabToImage(result => {
                    root.Drag.imageSource = result.url
                }, Qt.size(root.width, root.height))
            }
        }
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton) root.itemClicked()
            else root.menuTriggered()
        }
    }

    // Hide the original card while the drag snapshot follows the cursor.
    opacity: root.Drag.active ? 0 : 1.0

    AppToolTip {
        visible: root.hovered && root.display.length > 0 && !root.Drag.active
        title: root.display
        description: root.description
    }

    Keys.onReturnPressed: root.itemClicked()
    Keys.onSpacePressed: root.itemClicked()
}
