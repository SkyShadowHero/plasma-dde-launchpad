// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQml.Models 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import launchpad.compat 1.0 as D
import org.kde.plasma.plasmoid 2.0
import "windowed" as WindowedLaunchpad
import plasma.applet.org.kde.plasma.launchpad.skyler

Control {
    id: root

    property var icons: undefined
    property int maxIconSize: 128
    property int maxIconSizeInFolder: 64
    readonly property string text: (typeof display === "string" && display.startsWith("internal/category/"))
                                   ? launcher.getCategoryName(display.substring(18)) : (display || "")
    property string iconSource: ""
    property bool dndEnabled: false
    property bool isDragHover: false
    readonly property bool isWindowedMode: LauncherController.currentFrame === "WindowedFrame"
    property alias displayFont: iconItemLabel.font
    property real iconScaleFactor: 1.0
    property bool iconIntroAnimRunning: false

    Accessible.name: iconItemLabel.text
    signal folderClicked()
    signal itemClicked()
    signal menuTriggered()

    Drag.dragType: Drag.Automatic

    contentItem: Button {
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        flat: true
        contentItem: Column {
            anchors.fill: parent

            Item {
                width: root.width
                height: isWindowedMode ? 7 : root.height / 9
            }

            Item {
                id: iconContainer
                width: parent.width / 2
                height: width
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    id: dragAndFolderBackground
                    visible: root.icons !== undefined || (root.isDragHover && !root.isWindowedMode)
                    opacity: visible ? 1 : 0
                    scale: (root.isDragHover && !root.isWindowedMode) ? 1.2 : 1
                    color: "#26FFFFFF"
                    anchors.fill: parent
                    radius: 12
                    Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                }

                Loader {
                    id: iconLoader
                    anchors.fill: parent
                    asynchronous: true
                    sourceComponent: root.icons !== undefined ? folderComponent : imageComponent

                    MouseArea {
                        id: mouseArea
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        drag.target: root.dndEnabled ? root : null
                        drag.threshold: 4
                        onPressed: function (mouse) {
                            if (mouse.button === Qt.LeftButton && root.dndEnabled) {
                                root.Drag.hotSpot = mapToItem(iconLoader, Qt.point(mouse.x, mouse.y))
                                iconLoader.grabToImage(function (result) {
                                    root.Drag.imageSource = result.url
                                })
                            }
                        }
                        drag.onActiveChanged: function () {
                            if (drag.active) {
                                if (typeof dndItem !== "undefined") {
                                    dndItem.currentlyDraggedId = root.Drag.mimeData["text/x-dde-launcher-dnd-desktopId"]
                                    dndItem.currentlyDraggedIconName = root.iconSource
                                    dndItem.Drag.hotSpot = root.Drag.hotSpot
                                    dndItem.Drag.mimeData = root.Drag.mimeData
                                    dndItem.Drag.imageSource = root.Drag.imageSource
                                    dndItem.mergeSize = Math.min(iconLoader.width, iconLoader.height)
                                    Qt.callLater(function () { dndItem.Drag.active = true })
                                }
                            }
                        }
                        onClicked: function (mouse) {
                            if (mouse.button === Qt.LeftButton) {
                                if (typeof model !== "undefined" && model.itemType === ItemArrangementProxyModel.FolderItemType)
                                    root.folderClicked()
                                else
                                    root.itemClicked()
                            } else if (mouse.button === Qt.RightButton) {
                                root.menuTriggered()
                            }
                        }
                    }
                }

                D.DciIcon {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    name: "emblem_autostart"
                    visible: typeof autoStart !== "undefined" && autoStart
                    sourceSize: Qt.size(16, 16)
                }

                Component {
                    id: folderComponent
                    Item {
                        id: folderItem
                        anchors.fill: parent
                        readonly property int spacing: 8
                        readonly property real itemWidth: (width - spacing * 3) / 2
                        readonly property real itemHeight: (height - spacing * 3) / 2
                        function getItemX(idx) { return spacing + (idx % 2) * (itemWidth + spacing) }
                        function getItemY(idx) { return spacing + Math.floor(idx / 2) * (itemHeight + spacing) }
                        Repeater {
                            model: root.icons
                            D.DciIcon {
                                x: folderItem.getItemX(index)
                                y: folderItem.getItemY(index)
                                width: folderItem.itemWidth
                                height: folderItem.itemHeight
                                name: modelData
                                sourceSize: Qt.size(root.maxIconSizeInFolder, root.maxIconSizeInFolder)
                            }
                        }
                    }
                }
                Component {
                    id: imageComponent
                    D.DciIcon {
                        objectName: "appIcon"
                        anchors.fill: parent
                        name: root.iconSource
                        sourceSize: Qt.size(root.maxIconSize, root.maxIconSize)
                        scale: (iconContainer.width / root.maxIconSize) * root.iconScaleFactor
                    }
                }
            }

            Item {
                width: 1
                height: isWindowedMode ? 4 : root.height / 10
            }

            Label {
                id: iconItemLabel
                property bool singleRow: font.pixelSize > (isWindowedMode ? Helper.windowed.doubleRowMaxFontSize
                                                                          : Helper.fullscreen.doubleRowMaxFontSize)
                property bool isNewlyInstalled: typeof lastLaunchedTime !== "undefined" && lastLaunchedTime === 0
                                                && typeof recentInstallation !== "undefined" && recentInstallation
                                                && Plasmoid.configuration.showNewAppIndicator !== false
                visible: !root.isDragHover
                text: isNewlyInstalled ? ("<font color='" + D.DTK.accent + "' size='1'>●</font>&nbsp;&nbsp;" + root.text) : root.text
                textFormat: isNewlyInstalled ? Text.StyledText : Text.PlainText
                width: parent.width
                leftPadding: 2
                rightPadding: 2
                horizontalAlignment: Text.AlignHCenter
                wrapMode: singleRow ? Text.NoWrap : Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: singleRow ? 1 : 2
                color: D.ColorSelector.textColor
            }

            TapHandler {
                acceptedButtons: Qt.RightButton
                gesturePolicy: TapHandler.WithinBounds
                onTapped: root.menuTriggered()
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                gesturePolicy: TapHandler.WithinBounds
                onTapped: {
                    if (typeof model !== "undefined" && model.itemType === ItemArrangementProxyModel.FolderItemType)
                        root.folderClicked()
                    else
                        root.itemClicked()
                }
            }
        }
        ToolTip.text: root.text
        ToolTip.delay: 500
        ToolTip.visible: hovered && iconItemLabel.truncated
        background: WindowedLaunchpad.WindowedItemBackground {
            radius: root.isWindowedMode ? 8 : 18
            button: parent
        }
    }
    background: DebugBounding { Accessible.ignored: true }

    Keys.onSpacePressed: {
        if (typeof model !== "undefined" && model.itemType === ItemArrangementProxyModel.FolderItemType)
            root.folderClicked()
        else
            root.itemClicked()
    }
    Keys.onReturnPressed: Keys.onSpacePressed(event)
}
