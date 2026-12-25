// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import org.kde.kirigami as Kirigami
import org.kde.kitemmodels as KItemModels
import org.kde.plasma.private.kicker 0.1 as Kicker
import org.kde.plasma.private.sessions 2.0 as Sessions
import launchpad.compat 1.0 as D
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Control {
    id: control
    property Item keyTabTarget: shutdownBtn
    property Item nextKeyTabTarget
    property alias searchEdit: searchEdit
    padding: 0
    implicitHeight: 50

    // Win11-style footer band: a flat, semi-transparent wash that lifts the
    // bar one subtle layer above the card, with the same divider rule above.
    background: Rectangle {
        // DTK footer band: a light ink wash over the DTK surface.
        color: D.DTK.dark
            ? Qt.rgba(1, 1, 1, 0.05)
            : Qt.rgba(0, 0, 0, 0.025)
    }

    // Same source of truth as Plasma's Win11 launcher: Kicker.SystemModel
    // provides the available session actions (labels, icons, order) and
    // Sessions.SessionManagement asks before destructive actions.
    property var powerPrimaryActions: []
    property var powerMoreActions: []

    Kicker.SystemModel {
        id: systemModel
        onCountChanged: control.rebuildPowerActions()
        Component.onCompleted: control.rebuildPowerActions()
    }
    Sessions.SessionManagement {
        id: sessionManagement
    }

    function rebuildPowerActions() {
        const idRole = systemModel.KItemModels.KRoleNames.role("favoriteId")
        const primaryIds = ["lock-screen", "logout", "shutdown"]
        const primary = []
        const more = []
        for (let row = 0; row < systemModel.count; ++row) {
            const idx = systemModel.index(row, 0)
            const favoriteId = String(systemModel.data(idx, idRole) ?? "")
            if (favoriteId === "")
                continue
            const action = {
                row: row,
                favoriteId: favoriteId,
                label: String(systemModel.data(idx, Qt.DisplayRole) ?? ""),
                decoration: systemModel.data(idx, Qt.DecorationRole)
            }
            if (primaryIds.indexOf(favoriteId) >= 0)
                primary.push(action)
            else
                more.push(action)
        }
        primary.sort((a, b) => primaryIds.indexOf(a.favoriteId) - primaryIds.indexOf(b.favoriteId))
        control.powerPrimaryActions = primary
        control.powerMoreActions = more
    }

    function requestSession(favoriteId) {
        if (sessionManagement.state === Sessions.SessionManagement.Error)
            return false
        switch (favoriteId) {
        case "shutdown":
            sessionManagement.requestShutdown(Sessions.SessionManagement.ForcePrompt)
            return true
        case "reboot":
            sessionManagement.requestReboot(Sessions.SessionManagement.ForcePrompt)
            return true
        case "logout":
            sessionManagement.requestLogout(Sessions.SessionManagement.ForcePrompt)
            return true
        default:
            return false
        }
    }

    function triggerPowerAction(action) {
        if (!requestSession(action.favoriteId))
            systemModel.trigger(action.row, "", null)
        powerMenu.close()
        LauncherController.visible = false
    }

    property double _powerMenuClosedAt: 0
    property var _powerRowPool: []

    Component {
        id: powerRowComponent
        D.MenuItem {
            property var powerAction: null
            onTriggered: if (powerAction) control.triggerPowerAction(powerAction)
        }
    }

    function _findBackdropItem() {
        let p = control
        while (p) {
            if (p.objectName === "LauncherBleedItem")
                return p
            p = p.parent
        }
        return null
    }

    function syncPowerMenuRows() {
        const all = control.powerPrimaryActions.concat(control.powerMoreActions)
        const rows = []
        for (let i = 0; i < all.length; ++i) {
            let it = (i < control._powerRowPool.length) ? control._powerRowPool[i] : null
            if (!it) {
                it = powerRowComponent.createObject(control)
                control._powerRowPool.push(it)
            }
            const act = all[i]
            it.powerAction = act
            it.text = act.label
            it.icon.name = control.powerIconName(act.favoriteId)
            it.visible = true
            rows.push(it)
        }
        for (let j = rows.length; j < control._powerRowPool.length; ++j)
            control._powerRowPool[j].visible = false
        powerMenu._rows = rows
        powerMenu._attachRows()
    }

    function togglePowerPopup() {
        if (powerMenu.opened) {
            powerMenu.close()
            return
        }
        if (Date.now() - control._powerMenuClosedAt < 250)
            return
        syncPowerMenuRows()
        const win = control.Window.window
        if (win && win.contentItem && powerMenu.parent !== win.contentItem)
            powerMenu.parent = win.contentItem
        // Anchor just above the power button's left edge in window scene coords.
        const pos = shutdownBtn.mapToItem(null, 0, 0)
        powerMenu.anchorX = pos.x
        powerMenu.anchorY = pos.y - 4
        powerMenu.backdropItem = _findBackdropItem()
        powerMenu.open()
    }

    function powerIconName(favoriteId) {
        switch (favoriteId) {
        case "lock-screen": return "system-lock-screen"
        case "logout": return "system-log-out"
        case "shutdown": return "system-shutdown"
        case "reboot": return "system-reboot"
        case "suspend": return "system-suspend"
        case "hibernate": return "system-suspend-hibernate"
        case "switch-user": return "system-switch-user"
        default: return "system-shutdown"
        }
    }

    component PowerActionButton: D.ToolButton {
        id: actionBtn
        property string label: ""
        property var decoration: null
        property string fallbackIcon: "system-shutdown"
        // Bundled DDE glyphs (e.g. "more") are resolved through the
        // launchpad-icon provider; theme icons keep using Kirigami.Icon.
        property string localIcon: ""
        implicitWidth: 144
        width: parent ? parent.width : 144
        implicitHeight: 38
        height: 38
        leftPadding: 10
        rightPadding: 10
        topPadding: 0
        bottomPadding: 0
        background: WindowedItemBackground { button: actionBtn; radius: 6 }
        contentItem: RowLayout {
            spacing: 10
            Loader {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                sourceComponent: actionBtn.localIcon.length > 0 ? localGlyph : themeGlyph
                Component {
                    id: localGlyph
                    D.DciIcon {
                        sourceSize: Qt.size(18, 18)
                        name: actionBtn.localIcon
                    }
                }
                Component {
                    id: themeGlyph
                    Kirigami.Icon {
                        source: actionBtn.decoration && String(actionBtn.decoration).length > 0
                                ? actionBtn.decoration : actionBtn.fallbackIcon
                        animated: false
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                text: actionBtn.label
                color: D.ColorSelector.textColor
                font.pixelSize: 13
                elide: Text.ElideRight
            }
        }
    }

    contentItem: Item {
        RowLayout {
            id: barRow
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: 10
                rightMargin: 10
            }
            height: 30
            spacing: 8

            D.ToolButton {
                id: shutdownBtn
                objectName: "ShutdownBtn"
                implicitWidth: 30
                implicitHeight: 30
                icon.name: "launcher_power"
                icon.width: 16
                icon.height: 16
                background: WindowedItemBackground { button: shutdownBtn }
                ToolTip.visible: hovered
                ToolTip.delay: 500
                ToolTip.text: i18nc("@info:tooltip", "Power")
                Layout.alignment: Qt.AlignLeft | Qt.AlignVCenter
                onClicked: control.togglePowerPopup()
            }

            Item {
                Layout.fillWidth: true
                Layout.maximumWidth: 360
                Layout.alignment: Qt.AlignHCenter | Qt.AlignVCenter
                Layout.preferredHeight: 30
                D.SearchEdit {
                    id: searchEdit
                    objectName: "WindowedSearchEdit"
                    anchors.fill: parent
                    implicitHeight: 30
                    placeholder: i18nc("@info:placeholder", "Search")
                    onTextChanged: {
                        searchEdit.focus = true
                        SearchFilterProxyModel.setFilterRegularExpression(text.trim())
                        SearchFilterProxyModel.invalidate()
                    }
                }
            }

        }
    }

    // Power actions in the same Miuix glass menu used by app context menus.
    D.Menu {
        id: powerMenu
        objectName: "PowerPopup"
        onClosed: control._powerMenuClosedAt = Date.now()
    }

    // Hiding the launcher (deactivation, click on the panel/desktop, ...) must
    // also dismiss the power menu so it cannot reappear stale on the next open.
    Connections {
        target: LauncherController
        function onVisibleChanged(visible) {
            if (!visible)
                powerMenu.close()
        }
    }
}
