// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later

pragma ComponentBehavior: Bound

import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15

import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core 2.0 as PlasmaCore
import org.kde.plasma.extras 2.0 as PlasmaExtras
import org.kde.plasma.components 3.0 as PlasmaComponents3
import org.kde.kirigami 2.20 as Kirigami

import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler
import "qml" as Launchpad
import "qml/windowed" as WindowedLaunchpad

PlasmoidItem {
    id: launcher
    objectName: "DdeLaunchpadApplet"

    Plasmoid.icon: Plasmoid.configuration.icon
    toolTipMainText: i18nc("@info:tooltip", "Launchpad")
    toolTipSubText: i18nc("@info:tooltip", "Search and launch applications")
    preferredRepresentation: compactRepresentation
    fullRepresentation: Item {}
    activationTogglesExpanded: false

    // Sync panel location with the Dock integration used by the ported QML.
    readonly property int dockPosition: {
        switch (Plasmoid.location) {
        case PlasmaCore.Types.TopEdge: return Qt.UpArrow
        case PlasmaCore.Types.LeftEdge: return Qt.LeftArrow
        case PlasmaCore.Types.RightEdge: return Qt.RightArrow
        default: return Qt.DownArrow
        }
    }
    readonly property bool isBottomDock: Plasmoid.location === PlasmaCore.Types.BottomEdge
    readonly property bool isTopDock: Plasmoid.location === PlasmaCore.Types.TopEdge
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Windowed launcher geometry. Resizing is done with OS-level system
    // resize via resize grips (like Plasma's own kickoff popup) and the
    // resulting size is remembered in the applet configuration.
    readonly property int rightPanelWidth: {
        const v = Number(Plasmoid.configuration.rightPanelWidth) || 600
        return Math.max(320, Math.min(900, v))
    }
    // App list (220) + sidebar/gaps (~40) + window frame slack (~20) + the
    // configurable usage panel. The extra slack keeps the right panel at its
    // full configured width instead of being squeezed by one column's worth.
    readonly property int defaultWindowWidth: 280 + rightPanelWidth
    readonly property int defaultWindowHeight: 666
    readonly property int minimumWindowWidth: 280 + 320
    readonly property int minimumWindowHeight: Math.round(Kirigami.Units.gridUnit * 16)
    property bool windowSized: false
    property var resizeOverlay: null

    // Place the centre anchor of the launcher window at the middle of the
    // panel edge (screen centre for a full-width panel), mirroring the
    // technique used by Plasma's own launcher and task previews. The popup
    // window is positioned relative to this item.
    function updatePopupAnchor() {
        const host = launcher.compactRepresentationItem
        if (!host)
            return
        const anchor = host.popupAnchorItem
        if (!anchor)
            return
        const win = host.Window.window
        if (!win)
            return
        const origin = host.mapToItem(null, 0, 0)
        if (vertical) {
            anchor.x = 0
            anchor.y = Math.round(win.height / 2 - origin.y)
        } else {
            anchor.x = Math.round(win.width / 2 - origin.x)
            anchor.y = 0
        }
        anchor.width = 1
        anchor.height = 1
    }

    // The side touching the panel must not offer a resize grip.
    function resizeEdgesAllowed(edges) {
        if (LauncherController.isFullScreenFrame)
            return false
        switch (Plasmoid.location) {
        case PlasmaCore.Types.BottomEdge:
            return !(edges & Qt.BottomEdge)
        case PlasmaCore.Types.TopEdge:
            return !(edges & Qt.TopEdge)
        case PlasmaCore.Types.LeftEdge:
            return !(edges & Qt.LeftEdge)
        case PlasmaCore.Types.RightEdge:
            return !(edges & Qt.RightEdge)
        default:
            return true
        }
    }

    // Restore the remembered size, or fall back to the default 610x480.
    // Fullscreen mode fills the whole available desktop instead.
    function applyWindowSize() {
        if (!launcherWindow)
            return
        if (LauncherController.isFullScreenFrame) {
            windowSized = false
            launcherWindow.width = Screen.desktopAvailableWidth
            launcherWindow.height = Screen.desktopAvailableHeight
            return
        }
        const savedWidth = Plasmoid.configuration.windowWidth || 0
        const savedHeight = Plasmoid.configuration.windowHeight || 0
        launcherWindow.width = Math.max(minimumWindowWidth, savedWidth > 0 ? savedWidth : defaultWindowWidth)
        launcherWindow.height = Math.max(minimumWindowHeight, savedHeight > 0 ? savedHeight : defaultWindowHeight)
        windowSized = true
    }

    function scheduleWindowSizeSave() {
        if (windowSized && !LauncherController.isFullScreenFrame)
            windowSizeSaveTimer.restart()
    }

    function saveWindowSizeNow() {
        if (!windowSized || LauncherController.isFullScreenFrame || !launcherWindow.visible)
            return
        const w = Math.round(launcherWindow.width)
        const h = Math.round(launcherWindow.height)
        if (w <= 0 || h <= 0)
            return
        if (Plasmoid.configuration.windowWidth !== w)
            Plasmoid.configuration.windowWidth = w
        if (Plasmoid.configuration.windowHeight !== h)
            Plasmoid.configuration.windowHeight = h
    }

    function resetWindowSize() {
        Plasmoid.configuration.windowWidth = 0
        Plasmoid.configuration.windowHeight = 0
        windowSized = false
        applyWindowSize()
    }

    Component.onCompleted: {
        DesktopIntegration.dockPosition = dockPosition
        // Full-screen mode is temporarily disabled; always open windowed.
        LauncherController.currentFrame = "WindowedFrame"
        launcher.expanded = false
        applyWindowSize()
        resizeOverlay = resizeOverlayComponent.createObject(launcherWindow.contentItem)
        syncAutoRecommend()
    }
    onDockPositionChanged: DesktopIntegration.dockPosition = dockPosition

    // The real launcher is our own PopupPlasmaWindow. The shell's expanded
    // popup (fullRepresentation) is an empty Item and must never open: if it
    // does it steals focus and the launcher window closes right away, which
    // makes the first click look like it did nothing.
    Connections {
        target: launcher
        function onExpandedChanged() {
            if (launcher.expanded)
                launcher.expanded = false
        }
    }

    // Opening and closing are idempotent instead of a toggle: a click can
    // reach both the compact MouseArea and Plasmoid.activated. The MouseArea
    // remembers whether the launcher was open on press, so the release always
    // ends in the intended state even if the shell already emitted activated.
    property bool wasVisibleOnPress: false
    property double lastPointerToggleTime: 0
    property double openedAt: 0
    function openLauncher() {
        if (LauncherController.visible)
            return
        if (launcher.expanded)
            launcher.expanded = false
        applyWindowSize()
        updatePopupAnchor()
        openedAt = Date.now()
        LauncherController.visible = true
    }
    function closeLauncher() {
        if (LauncherController.visible)
            LauncherController.visible = false
    }
    // The shell can emit Plasmoid.activated() for the same click that reached
    // the compact MouseArea. Ignore that duplicate so the first click opens
    // the launcher instead of opening and immediately closing it again.
    function handlePlasmoidActivated() {
        if (Date.now() - lastPointerToggleTime < 350)
            return
        if (LauncherController.visible)
            closeLauncher()
        else
            openLauncher()
    }
    function toggleLauncher() {
        if (LauncherController.visible)
            closeLauncher()
        else
            openLauncher()
    }

    function launchApp(desktopId) {
        DesktopIntegration.launchByDesktopId(desktopId)
        LauncherController.visible = false
    }

    function getCategoryName(section) {
        const name = AppsModel.categoryName(Number(section))
        return name.length > 0 ? name : i18nc("@item:inlistbox category", "Others")
    }

    property var activeMenu: null
    property Component appContextMenuCom: Launchpad.AppItemMenu {}
    property bool glassPrewarmActive: false
    property bool glassPrewarmDone: false
    function showContextMenu(obj, model, additionalProps = {}) {
        if (!obj || !launcherWindow.visible)
            return
        closeContextMenu()
        const contentOrigin = launcherWindow.contentItem
        const fallbackPos = obj.mapToItem(contentOrigin, obj.width * 0.6, obj.height * 0.5)
        const props = Object.assign({
            display: model.display,
            desktopId: model.desktopId,
            iconName: model.iconName,
            hideDisplayScalingMenu: Math.abs(DesktopIntegration.scaleFactor - 1.0) < 0.0001,
            hideMoveToTopMenu: true,
            autoStart: model.autoStart,
            anchorX: fallbackPos.x,
            anchorY: fallbackPos.y,
            backdropItem: bleedItem
        }, additionalProps)
        const menu = appContextMenuCom.createObject(launcherWindow.contentItem, props)
        menu.closed.connect(menu.destroy)
        menu.popup()
        activeMenu = menu
    }
    function closeContextMenu() {
        if (activeMenu) {
            activeMenu.close()
            activeMenu = null
        }
    }
    function focusLauncherContent() {
        const frame = frameLoader.item
        if (frame && frame.initialFocusItem) {
            frame.initialFocusItem.forceActiveFocus()
            return
        }
        launcherContainer.forceActiveFocus()
    }

    compactRepresentation: Item {
        id: compactRoot
        implicitWidth: Kirigami.Units.iconSizes.medium
        implicitHeight: Kirigami.Units.iconSizes.medium
        Layout.preferredWidth: implicitWidth
        Layout.preferredHeight: implicitHeight
        Layout.minimumWidth: implicitWidth
        Layout.minimumHeight: implicitHeight

        // Centre anchor for the launcher popup. It lives in the compact
        // representation's window (the panel), so the popup can be positioned
        // relative to it exactly like Plasma places its own launcher popup.
        readonly property Item popupAnchorItem: popupAnchor
        Item {
            id: popupAnchor
            visible: true
            opacity: 0
            enabled: false
            width: 1
            height: 1
        }

        Kirigami.Icon {
            id: icon
            anchors.centerIn: parent
            width: Math.min(parent.width, Kirigami.Units.iconSizes.medium)
            height: width
            source: Plasmoid.icon
            active: compactMouse.containsMouse
            transformOrigin: Item.Center
            // Press feedback: the panel icon dips to 80% while the button is
            // held and springs back up on release.
            scale: compactMouse.pressed && compactMouse.containsMouse ? 0.80 : 1.0
            Behavior on scale {
                NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
            }
        }
        MouseArea {
            id: compactMouse
            anchors.fill: parent
            // Left click toggles the launcher. Right click is deliberately
            // left unhandled so Plasma's own default applet context menu
            // (Configure, Remove, ...) opens, exactly like a stock applet.
            acceptedButtons: Qt.LeftButton
            hoverEnabled: true
            onPressed: mouse => {
                launcher.wasVisibleOnPress = LauncherController.visible
            }
            onClicked: mouse => {
                launcher.lastPointerToggleTime = Date.now()
                if (launcher.wasVisibleOnPress)
                    closeLauncher()
                else
                    openLauncher()
            }
        }
    }

    // The automatic recommendation switch lives in the applet settings.
    // Keep UsagePreferences (which drives the recommendation proxy model) in
    // sync with the applet configuration.
    function syncAutoRecommend() {
        const enabled = Plasmoid.configuration.autoRecommend ?? false
        if (UsagePreferences.autoRecommend !== enabled)
            UsagePreferences.autoRecommend = enabled
    }
    Connections {
        target: Plasmoid.configuration
        function onAutoRecommendChanged() {
            launcher.syncAutoRecommend()
        }
        function onValueChanged(key, value) {
            if (key === "autoRecommend" && UsagePreferences.autoRecommend !== !!value)
                UsagePreferences.autoRecommend = !!value
        }
    }

    // Safe visual parent for the popup: compactRepresentationItem is not
    // available until Plasma creates the compact representation, and passing
    // undefined to the QQuickItem* property logged a QML assignment warning.
    function popupVisualParent() {
        const host = launcher.compactRepresentationItem
        if (!host)
            return null
        if (Plasmoid.configuration?.centerPopup ?? false)
            return host.popupAnchorItem ?? null
        return host
    }

    Timer {
        id: windowSizeSaveTimer
        interval: 250
        repeat: false
        onTriggered: launcher.saveWindowSizeNow()
    }

    // Resize grips live in the window root so they hit-test at the real frame
    // edge and only cover the theme padding, leaving content interactive.
    Component {
        id: resizeOverlayComponent

        Item {
            anchors.fill: parent
            z: 1000
            visible: true

            MouseArea {
                anchors { left: parent.left; right: parent.right; top: parent.top }
                height: Math.max(4, launcherWindow.topPadding)
                visible: launcher.resizeEdgesAllowed(Qt.TopEdge)
                cursorShape: Qt.SizeVerCursor
                onPressed: launcherWindow.startSystemResize(Qt.TopEdge)
            }
            MouseArea {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: Math.max(4, launcherWindow.bottomPadding)
                visible: launcher.resizeEdgesAllowed(Qt.BottomEdge)
                cursorShape: Qt.SizeVerCursor
                onPressed: launcherWindow.startSystemResize(Qt.BottomEdge)
            }
            MouseArea {
                anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                width: Math.max(4, launcherWindow.leftPadding)
                visible: launcher.resizeEdgesAllowed(Qt.LeftEdge)
                cursorShape: Qt.SizeHorCursor
                onPressed: launcherWindow.startSystemResize(Qt.LeftEdge)
            }
            MouseArea {
                anchors { right: parent.right; top: parent.top; bottom: parent.bottom }
                width: Math.max(4, launcherWindow.rightPadding)
                visible: launcher.resizeEdgesAllowed(Qt.RightEdge)
                cursorShape: Qt.SizeHorCursor
                onPressed: launcherWindow.startSystemResize(Qt.RightEdge)
            }
            MouseArea {
                anchors { left: parent.left; top: parent.top }
                width: Math.max(4, launcherWindow.leftPadding)
                height: Math.max(4, launcherWindow.topPadding)
                visible: launcher.resizeEdgesAllowed(Qt.TopEdge | Qt.LeftEdge)
                cursorShape: Qt.SizeFDiagCursor
                onPressed: launcherWindow.startSystemResize(Qt.TopEdge | Qt.LeftEdge)
                onDoubleClicked: launcher.resetWindowSize()
            }
            MouseArea {
                anchors { right: parent.right; top: parent.top }
                width: Math.max(4, launcherWindow.rightPadding)
                height: Math.max(4, launcherWindow.topPadding)
                visible: launcher.resizeEdgesAllowed(Qt.TopEdge | Qt.RightEdge)
                cursorShape: Qt.SizeBDiagCursor
                onPressed: launcherWindow.startSystemResize(Qt.TopEdge | Qt.RightEdge)
                onDoubleClicked: launcher.resetWindowSize()
            }
            MouseArea {
                anchors { left: parent.left; bottom: parent.bottom }
                width: Math.max(4, launcherWindow.leftPadding)
                height: Math.max(4, launcherWindow.bottomPadding)
                visible: launcher.resizeEdgesAllowed(Qt.BottomEdge | Qt.LeftEdge)
                cursorShape: Qt.SizeBDiagCursor
                onPressed: launcherWindow.startSystemResize(Qt.BottomEdge | Qt.LeftEdge)
                onDoubleClicked: launcher.resetWindowSize()
            }
            MouseArea {
                anchors { right: parent.right; bottom: parent.bottom }
                width: Math.max(4, launcherWindow.rightPadding)
                height: Math.max(4, launcherWindow.bottomPadding)
                visible: launcher.resizeEdgesAllowed(Qt.BottomEdge | Qt.RightEdge)
                cursorShape: Qt.SizeFDiagCursor
                onPressed: launcherWindow.startSystemResize(Qt.BottomEdge | Qt.RightEdge)
                onDoubleClicked: launcher.resetWindowSize()
            }
        }
    }

    // ── Launcher window (windowed 610x480 or fullscreen) ─────────────
    PlasmaCore.PopupPlasmaWindow {
        id: launcherWindow
        mainItem: launcherContainer
        visualParent: launcher.popupVisualParent()
        popupDirection: {
            switch (Plasmoid.location) {
            case PlasmaCore.Types.TopEdge: return Qt.BottomEdge
            case PlasmaCore.Types.LeftEdge: return Qt.RightEdge
            case PlasmaCore.Types.RightEdge: return Qt.LeftEdge
            default: return Qt.TopEdge
            }
        }
        margin: (Plasmoid.containmentDisplayHints & PlasmaCore.Types.ContainmentPrefersFloatingApplets)
            ? Kirigami.Units.largeSpacing : 0
        floating: Plasmoid.location === PlasmaCore.Types.Floating
        // Deactivation is handled below with a short grace period after
        // opening: the very first click on an unfocused panel can deliver a
        // late focus change that would otherwise hide the window at once.
        hideOnWindowDeactivate: false
        animated: true
        minimumWidth: launcher.minimumWindowWidth
        minimumHeight: launcher.minimumWindowHeight

        width: defaultWindowWidth
        height: defaultWindowHeight

        onWidthChanged: launcher.scheduleWindowSizeSave()
        onHeightChanged: launcher.scheduleWindowSizeSave()

        visible: LauncherController.visible
        onVisibleChanged: {
            if (visible) {
                applyWindowSize()
                updatePopupAnchor()
                DesktopIntegration.dockPosition = dockPosition
                DesktopIntegration.setDockGeometry(Qt.rect(launcherWindow.x, launcherWindow.y,
                                                           launcherWindow.width, launcherWindow.height))
                requestActivate()
                Qt.callLater(() => {
                    if (launcherWindow.visible) {
                        launcherWindow.requestActivate()
                        launcher.focusLauncherContent()
                    }
                })
                if (!launcher.glassPrewarmDone)
                    glassPrewarmTimer.restart()
            } else {
                windowSizeSaveTimer.stop()
                saveWindowSizeNow()
                glassPrewarmTimer.stop()
                glassPrewarmDoneTimer.stop()
                launcher.glassPrewarmActive = false
                closeContextMenu()
                confirmUninstallDlg.close()
            }
        }
        onClosing: LauncherController.visible = false
        onActiveChanged: {
            if (active && visible)
                launcher.focusLauncherContent()
            if (active || !visible)
                return
            // Ignore the transient deactivation that can happen right after
            // the window is first shown and ask for focus again instead.
            if (Date.now() - launcher.openedAt < 350) {
                requestActivate()
                return
            }
            if (Plasmoid.configuration.hideOnWindowDeactivate)
                LauncherController.visible = false
        }

        Item {
            id: launcherContainer
            // PopupPlasmaWindow manages the geometry of mainItem and sizes it
            // to the dialog's content area (inside the frame padding). Do not
            // bind width/height to the window: that makes the content overlap
            // the bottom padding and clips the bottom bar after a resize.
            implicitWidth: 1
            implicitHeight: 1

            // Compile the context-menu effect pipelines while the launcher is
            // already visible, so the first right-click is not hit by a
            // one-time shader compilation stall.
            D.MenuGlassPrewarm {
                width: 1
                height: 1
                z: -1
                visible: launcher.glassPrewarmActive && launcherWindow.visible
            }

            // Plasma's dialog frame reserves an inner padding around mainItem.
            // The DDE layout is edge-to-edge, so let its content bleed into
            // that padding and fill the whole window card; otherwise the
            // bottom bar and side bar look inset and off-centre.
            Item {
                id: bleedItem
                objectName: "LauncherBleedItem"
                // Plasma's window card surface, exposed for the frosted-glass
                // menus so they still have an opaque backdrop without the
                // launcher painting a custom window background.
                property Item windowBackgroundItem:
                    LauncherController.windowBackgroundItem(launcherWindow)
                anchors.fill: parent
                anchors.leftMargin: -launcherWindow.leftPadding
                anchors.rightMargin: -launcherWindow.rightPadding
                anchors.topMargin: -launcherWindow.topPadding
                anchors.bottomMargin: -launcherWindow.bottomPadding

                Loader {
                    id: frameLoader
                    anchors.fill: parent
                    active: launcherWindow.visible
                    sourceComponent: windowedComponent
                }
            }

            Component {
                id: fullscreenComponent
                Launchpad.FullscreenFrame {}
            }
            Component {
                id: windowedComponent
                WindowedLaunchpad.WindowedFrame {}
            }

            PlasmaComponents3.Dialog {
                id: confirmUninstallDlg
                property string appId: ""
                property string appName: ""
                title: i18nc("@title:window", "Uninstall Application")
                modal: true
                standardButtons: PlasmaComponents3.Dialog.Cancel | PlasmaComponents3.Dialog.Ok
                onAccepted: {
                    DesktopIntegration.uninstallApp(appId)
                    LauncherController.setAvoidHide(false)
                }
                onRejected: LauncherController.setAvoidHide(false)
                contentItem: PlasmaComponents3.Label {
                    text: i18nc("@info", "Are you sure you want to uninstall \"%1\"?", confirmUninstallDlg.appName)
                    wrapMode: Text.Wrap
                }
            }

            Keys.onEscapePressed: event => {
                if (confirmUninstallDlg.visible)
                    return
                if (LauncherController.currentFrame === "FullscreenFrame" && LauncherController.isFullScreenFrame) {
                    // Escape in fullscreen first closes folder popups via child focus handling.
                }
                LauncherController.visible = false
            }
        }
    }

    Timer {
        id: glassPrewarmTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (!launcherWindow.visible || launcher.glassPrewarmDone)
                return
            launcher.glassPrewarmActive = true
            glassPrewarmDoneTimer.restart()
        }
    }

    Timer {
        id: glassPrewarmDoneTimer
        interval: 1000
        repeat: false
        onTriggered: {
            launcher.glassPrewarmActive = false
            launcher.glassPrewarmDone = true
        }
    }

    Connections {
        target: LauncherController
        function onVisibleChanged(visible) {
            if (!visible)
                LauncherController.setAvoidHide(true)
        }
        function onCurrentFrameChanged() {
            launcher.applyWindowSize()
        }
    }

    onWidthChanged: updatePopupAnchor()
    onHeightChanged: updatePopupAnchor()

    Connections {
        target: Plasmoid
        function onActivated() {
            launcher.handlePlasmoidActivated()
        }
    }

    Connections {
        target: launcher.compactRepresentationItem ? launcher.compactRepresentationItem.Window.window : null
        function onWidthChanged() { launcher.updatePopupAnchor() }
        function onHeightChanged() { launcher.updatePopupAnchor() }
    }
}
