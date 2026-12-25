// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQuick.Controls 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

Loader {
    id: root

    property string display: ""
    property string desktopId: ""
    property string iconName: ""
    property real anchorX: 0
    property real anchorY: 0
    property Item backdropItem: null
    property bool hideMoveToTopMenu: false
    property bool hideDisplayScalingMenu: false
    property bool autoStart: false
    property bool isPinned: UsagePreferences.pinned.includes(desktopId)
    property bool isRecentItem: false
    property bool isFrequentlyUsedItem: false
    readonly property bool isFullscreen: LauncherController.currentFrame === "FullscreenFrame"
    readonly property bool isHorizontalDock: DesktopIntegration.dockPosition === Qt.UpArrow || DesktopIntegration.dockPosition === Qt.DownArrow
    readonly property int dockSpacing: (isHorizontalDock ? DesktopIntegration.dockGeometry.height : DesktopIntegration.dockGeometry.width) / Screen.devicePixelRatio
    signal closed()

    Component {
        id: contextMenuComp
        D.Menu {
            id: contextMenu
            objectName: "ContextMenu"
            anchorX: root.anchorX
            anchorY: root.anchorY
            backdropItem: root.backdropItem

            D.MenuItem {
                objectName: "Open"
                text: i18nc("@action:inmenu", "Open")
                enabled: !root.desktopId.startsWith("internal/folders/")
                onTriggered: launcher.launchApp(root.desktopId)
            }
            D.MenuItem {
                objectName: "Edit"
                text: i18nc("@action:inmenu", "Edit")
                enabled: !root.desktopId.startsWith("internal/")
                onTriggered: DesktopIntegration.editDesktopFile(root.desktopId)
            }
            D.MenuItem {
                objectName: "MoveToTopMenu"
                visible: !root.hideMoveToTopMenu
                enabled: visible
                text: i18nc("@action:inmenu", "Move to Top")
                onTriggered: ItemArrangementProxyModel.bringToFront(root.desktopId)
            }
            D.MenuItem {
                objectName: "RemoveFromDesktop"
                enabled: !root.desktopId.startsWith("internal/folders/")
                text: DesktopIntegration.isOnDesktop(root.desktopId)
                      ? i18nc("@action:inmenu", "Remove from desktop")
                      : i18nc("@action:inmenu", "Send to desktop")
                onTriggered: {
                    if (DesktopIntegration.isOnDesktop(root.desktopId))
                        DesktopIntegration.removeFromDesktop(root.desktopId)
                    else
                        DesktopIntegration.sendToDesktop(root.desktopId)
                }
            }
            D.MenuItem {
                objectName: "RemoveFromDock"
                enabled: !root.desktopId.startsWith("internal/") || (root.desktopId.startsWith("internal/folders/") && root.desktopId !== "internal/folders/0")
                text: DesktopIntegration.isDockedApp(root.desktopId)
                      ? i18nc("@action:inmenu", "Remove from dock")
                      : i18nc("@action:inmenu", "Send to dock")
                onTriggered: {
                    if (DesktopIntegration.isDockedApp(root.desktopId))
                        DesktopIntegration.removeFromDock(root.desktopId)
                    else
                        DesktopIntegration.sendToDock(root.desktopId)
                }
            }
            D.MenuItem {
                objectName: "PinFrequentlyUsed"
                text: root.isPinned ? i18nc("@action:inmenu", "Unpin from Frequently Used")
                                    : i18nc("@action:inmenu", "Pin to Frequently Used")
                onTriggered: UsagePreferences.setPinned(root.desktopId, !root.isPinned)
            }
            D.MenuItem {
                objectName: "DontRecommend"
                visible: root.isFrequentlyUsedItem && !root.isPinned
                enabled: visible
                text: i18nc("@action:inmenu", "Don't Recommend")
                onTriggered: UsagePreferences.dontRecommend(root.desktopId)
            }
            D.MenuItem {
                objectName: "RemoveRecentlyInstalled"
                visible: root.isRecentItem
                enabled: visible
                text: i18nc("@action:inmenu", "Remove")
                onTriggered: UsagePreferences.removeRecent(root.desktopId)
            }
            D.MenuItem {
                objectName: "RemoveFromStartup"
                enabled: !root.desktopId.startsWith("internal/folders/")
                text: root.autoStart ? i18nc("@action:inmenu", "Remove from startup")
                                     : i18nc("@action:inmenu", "Add to startup")
                onTriggered: DesktopIntegration.setAutoStart(root.desktopId, !root.autoStart)
            }
            D.MenuItem {
                objectName: "DisableDisplayScaling"
                visible: !root.hideDisplayScalingMenu
                enabled: visible && !root.desktopId.startsWith("internal/folders/")
                checkable: true
                checked: DesktopIntegration.disableScale(root.desktopId) > 0
                text: i18nc("@action:inmenu", "Disable display scaling")
                onTriggered: DesktopIntegration.setDisableScale(root.desktopId, checked ? 1.0 : 0.0)
            }
            D.MenuItem {
                objectName: "Uninstall"
                enabled: !root.desktopId.startsWith("internal/folders/") && !DesktopIntegration.appIsCompulsoryForDesktop(root.desktopId)
                text: i18nc("@action:inmenu", "Uninstall")
                onTriggered: {
                    if (LauncherController.currentFrame !== "FullscreenFrame") {
                        LauncherController.setAvoidHide(true)
                        LauncherController.visible = false
                    } else {
                        LauncherController.setAvoidHide(false)
                    }
                    if (!DesktopIntegration.shouldSkipConfirmUninstallDialog(root.desktopId)) {
                        confirmUninstallDlg.appName = root.display
                        confirmUninstallDlg.appId = root.desktopId
                        confirmUninstallDlg.open()
                    } else {
                        DesktopIntegration.uninstallApp(root.desktopId)
                    }
                }
            }
            onClosed: {
                root.closed()
                root.destroy()
            }
        }
    }

    Connections {
        target: LauncherController
        function onVisibleChanged(visible) {
            if (!LauncherController.visible && item)
                item.close()
        }
    }

    asynchronous: true
    sourceComponent: contextMenuComp
    function popup() { active = true }
    function close() { active = false }
    onStatusChanged: if (status === Loader.Ready && item) item.popup()
}
