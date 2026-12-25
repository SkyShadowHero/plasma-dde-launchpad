// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler

Loader {
    id: root
    property string display: ""
    property string desktopId: ""
    property string iconName: ""
    property bool autoStart: false
    signal closed()

    Component {
        id: contextMenuComp
        D.Menu {
            D.MenuItem {
                text: i18nc("@action:inmenu", "Uninstall")
                onTriggered: DesktopIntegration.uninstallApp(root.desktopId)
            }
            onClosed: { root.closed(); root.destroy() }
        }
    }

    asynchronous: true
    sourceComponent: contextMenuComp
    function popup() { active = true }
    function close() { active = false }
    onStatusChanged: if (status === Loader.Ready && item) item.popup()
}
