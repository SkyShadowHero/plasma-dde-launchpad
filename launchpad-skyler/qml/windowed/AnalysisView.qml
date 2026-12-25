// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import org.kde.plasma.plasmoid
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Control {
    id: control
    property Item keyTabTarget: frequentlyUsedView.keyTabTarget
    property Item nextKeyTabTarget
    signal folderClicked(string folderId, string folderName, point triggerPosition)
    readonly property bool showRecentlyOpened: Plasmoid.configuration.showRecentlyOpened !== false

    onFocusChanged: if (focus) keyTabTarget.focus = true

    FrequentlyUsedProxyModel {
        id: freqUsedModel
        sourceModel: ItemArrangementProxyModel
        recentlyOpenedModel: recentlyOpenedView.visibleModel
    }

    RecentlyOpenedProxyModel {
        id: recentSource
        sourceModel: AppsModel
    }

    contentItem: Item {
        id: panelRoot

        // The usage panel never scrolls vertically: frequent apps are paged
        // by the wheel and the recently opened row is pinned at the bottom.
        Item {
            id: panel
            objectName: "UsagePanel"
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                bottom: recentlyOpenedView.visible ? recentlyOpenedView.top : parent.bottom
            }
            clip: true

            Column {
                id: sections
                width: panel.width
                topPadding: 4
                bottomPadding: 8
                spacing: -Helper.frequentlyUsed.cellPaddingRows / 2

                FrequentlyUsedView {
                    id: frequentlyUsedView
                    objectName: "FrequentlyUsedView"
                    width: parent.width
                    model: freqUsedModel
                    availableHeight: panel.height - 12
                    maxCount: recentlyOpenedView.visible ? 12 : 16
                    nextKeyTabTarget: recentlyOpenedView.visible ? recentlyOpenedView.keyTabTarget : control.nextKeyTabTarget
                    onFolderClicked: (id, name, pt) => control.folderClicked(id, name, mapToItem(control, pt))
                }
            }
        }

        // The recently opened row is pinned to the bottom of the panel, so it
        // never drifts upwards when the frequently used list is short.
        RecentlyOpenedView {
            id: recentlyOpenedView
            objectName: "RecentlyOpenedView"
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            model: recentSource
            visible: control.showRecentlyOpened && count > 0
            nextKeyTabTarget: control.nextKeyTabTarget
        }

        // Wheel over the whole usage panel flips Frequent Used pages. Both
        // vertical and horizontal wheel/trackpad gestures are supported. A
        // transparent MouseArea sits on top so wheel events always reach it —
        // WheelHandler here was never triggered over the cards in plasma.
        MouseArea {
            id: pageWheelArea
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            hoverEnabled: false
            z: 100
            property real lastFlip: 0
            onWheel: wheel => {
                if (frequentlyUsedView.pageCount <= 1)
                    return
                const dx = wheel.pixelDelta.x
                const dy = wheel.pixelDelta.y
                const ax = wheel.angleDelta.x
                const ay = wheel.angleDelta.y
                let step = 0
                if (Math.abs(dx) + Math.abs(ax) > Math.abs(dy) + Math.abs(ay)) {
                    const horizontal = Math.abs(ax) >= Math.abs(dx) ? ax : dx
                    if (horizontal !== 0)
                        step = horizontal > 0 ? 1 : -1
                } else if (dy !== 0 || ay !== 0) {
                    const vertical = Math.abs(ay) >= Math.abs(dy) ? ay : dy
                    if (vertical !== 0)
                        step = vertical < 0 ? 1 : -1
                }
                if (step === 0)
                    return
                const now = Date.now()
                wheel.accepted = true
                if (now - lastFlip < 110)
                    return
                lastFlip = now
                if (step > 0)
                    frequentlyUsedView.nextPage()
                else
                    frequentlyUsedView.prevPage()
            }
        }

        DropArea {
            id: pinDrop
            anchors.fill: panel
            keys: [Helper.frequentlyUsed.pinMimeType]
            property point pointer
            function track(event) {
                pointer = Qt.point(event.x, event.y)
                frequentlyUsedView.highlightPin(mapToItem(frequentlyUsedView, pointer))
            }
            function clearTarget() {
                frequentlyUsedView.clearPinPreview()
            }
            onEntered: drag => track(drag)
            onPositionChanged: drag => track(drag)
            onExited: clearTarget()
            onDropped: drop => {
                track(drop)
                const id = drop.getDataAsString(Helper.frequentlyUsed.pinMimeType)
                if (frequentlyUsedView.dropPin(id))
                    drop.acceptProposedAction()
                clearTarget()
            }
        }
    }

    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (!LauncherController.visible) {
                pinDrop.clearTarget()
                frequentlyUsedView.resetPage()
            }
        }
    }
}
