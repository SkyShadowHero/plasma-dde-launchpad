// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtQuick.Window 2.15
import launchpad.compat 1.0 as D
import "windowed" as Windowed
import plasma.applet.org.kde.plasma.launchpad.skyler

Popup {
    id: root
    objectName: "FolderGridViewPopup"

    property alias currentFolderId: folderLoader.currentFolderId
    property alias innerItem: folderLoader.item
    property alias folderName: folderLoader.folderName
    property var currentDragItem: null
    property var folderNameFont: D.DTK.fontManager.t2
    required property point centerPosition
    readonly property bool isWindowedMode: LauncherController.currentFrame === "WindowedFrame"
    property int cs: 110
    property real dpr: Screen.devicePixelRatio

    function onDragEnter(item) {
        currentDragItem = item
    }
    function onDragExit(item) {
        if (currentDragItem === item) {
            currentDragItem = null
            Qt.callLater(function () {
                if (currentDragItem === null)
                    root.close()
            })
        }
    }

    modal: true
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
    width: cs * 4 + 20
    height: ((cs * 3) % 2 === 0 ? (cs * 3) : (cs * 3 + 1)) + 130
    padding: 10

    x: Math.round((centerPosition.x - width / 2) * dpr) / dpr
    y: Math.round((centerPosition.y - height / 2) * dpr) / dpr

    background: Rectangle {
        color: root.isWindowedMode
            ? (D.DTK.dark ? Qt.rgba(0.16, 0.16, 0.18, 0.97) : Qt.rgba(0.97, 0.97, 0.98, 0.98))
            : Qt.rgba(0.13, 0.13, 0.16, 0.96)
        radius: 18
        border.width: 1
        border.color: root.isWindowedMode ? D.DTK.border : Qt.rgba(1, 1, 1, 0.18)
    }

    onClosed: {
        folderLoader.currentFolderId = -1
        currentDragItem = null
    }

    Loader {
        id: folderLoader
        property string folderName: "Sample Text"
        property int currentFolderId: -1
        active: currentFolderId !== -1
        anchors.fill: parent
        sourceComponent: Control {
            background: DropArea {
                anchors.fill: parent
                onDropped: drop => {
                    const dragId = drop.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                    if (dragId !== "")
                        dropOnPage(dragId, "internal/folders/" + folderLoader.currentFolderId, folderPagesView.currentIndex)
                }
            }
            contentItem: Item {
                DropArea {
                    anchors.fill: parent
                    keys: ["text/x-dde-launcher-dnd-desktopId"]
                    onEntered: drag => root.onDragEnter(this)
                    onExited: root.onDragExit(this)
                }

                ColumnLayout {
                    id: contentRoot
                    anchors.fill: parent
                    spacing: root.isWindowedMode ? 0 : 5
                    property bool nameEditing: false
                    property alias folderName: folderNameEdit.text
                    property int titleMargin: root.isWindowedMode ? 20 : 30

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 48
                        TextInput {
                            id: folderNameEdit
                            objectName: "FolderNameEdit"
                            anchors.centerIn: parent
                            width: parent.width - 2 * contentRoot.titleMargin
                            visible: contentRoot.nameEditing
                            clip: true
                            font: root.folderNameFont
                            horizontalAlignment: Text.AlignHCenter
                            text: folderLoader.folderName
                            color: root.isWindowedMode ? D.ColorSelector.textColor : "white"
                            selectByMouse: true
                            maximumLength: 255
                            onEditingFinished: {
                                contentRoot.nameEditing = false
                                if (text === "")
                                    text = folderLoader.folderName
                                else
                                    ItemArrangementProxyModel.updateFolderName(folderLoader.currentFolderId, text)
                            }
                            Keys.onEscapePressed: {
                                text = folderLoader.folderName
                                contentRoot.nameEditing = false
                            }
                        }
                        Label {
                            anchors.centerIn: parent
                            visible: !contentRoot.nameEditing
                            text: folderLoader.folderName
                            font.family: root.folderNameFont.family
                            font.pointSize: root.folderNameFont.pointSize
                            font.bold: true
                            horizontalAlignment: Text.AlignHCenter
                            color: root.isWindowedMode ? D.ColorSelector.textColor : "white"
                        }
                        MouseArea {
                            anchors.fill: parent
                            visible: !contentRoot.nameEditing
                            onClicked: {
                                contentRoot.nameEditing = true
                                folderNameEdit.forceActiveFocus()
                                folderNameEdit.selectAll()
                            }
                        }
                        D.ToolButton {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            icon.name: "window-close"
                            onClicked: root.close()
                        }
                    }

                    SwipeView {
                        id: folderPagesView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        interactive: false
                        currentIndex: pageIndicator.currentIndex
                        Repeater {
                            model: ItemArrangementProxyModel.pageCount(folderLoader.currentFolderId)
                            delegate: Item {
                                id: pageItem
                                property int folderPageId: index
                                SortProxyModel {
                                    id: pageProxy
                                    sourceModel: MultipageSortFilterProxyModel {
                                        sourceModel: ItemArrangementProxyModel
                                        folderId: folderLoader.currentFolderId
                                        pageId: pageItem.folderPageId
                                    }
                                    sortRole: ItemArrangementProxyModel.IndexInPageRole
                                }
                                GridView {
                                    id: folderGridView
                                    anchors.fill: parent
                                    model: pageProxy
                                    cellWidth: root.cs
                                    cellHeight: root.cs
                                    clip: true
                                    highlightMoveDuration: 100
                                    delegate: Item {
                                        width: root.cs
                                        height: root.cs
                                        DropArea {
                                            anchors.fill: parent
                                            keys: ["text/x-dde-launcher-dnd-desktopId"]
                                            onDropped: drop => {
                                                const dragId = drop.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                                                if (dragId !== "" && dragId !== model.desktopId)
                                                    dropOnItem(dragId, model.desktopId, 0)
                                            }
                                        }
                                        IconItemDelegate {
                                            anchors { fill: parent; margins: 5 }
                                            iconSource: iconName || "application-x-desktop"
                                            dndEnabled: true
                                            Drag.mimeData: Helper.generateDragMimeData(model.desktopId)
                                            onItemClicked: launcher.launchApp(model.desktopId)
                                            onMenuTriggered: launcher.showContextMenu(this, model)
                                        }
                                    }
                                }
                            }
                        }
                    }

                    PageIndicator {
                        id: pageIndicator
                        Layout.alignment: Qt.AlignHCenter
                        count: folderPagesView.count
                        visible: count > 1
                        currentIndex: folderPagesView.currentIndex
                        interactive: true
                    }
                }
            }
        }
    }
}
