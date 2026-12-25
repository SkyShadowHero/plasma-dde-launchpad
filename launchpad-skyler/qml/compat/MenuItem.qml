// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami as Kirigami
import launchpad.compat 1.0 as D

// Miuix GlassPopupItem:
//   * 34px min height, 14px horizontal padding from the card edge
//   * 18px leading glyph, 8px gap, 13px Medium label (desktop scale)
//   * trailing 14px tick always reserved (transparent when unselected)
//   * pressed pill: 5px horizontal inset, 12px radius, 10% onSurface wash,
//     animated with MiuixIndication springs (press enter 0.99/0.15s,
//     release held 200ms then 0.99/0.30s; hover 1.0/0.6s in, 0.96/0.2s out)
AbstractButton {
    id: item
    signal triggered()
    onClicked: { if (item.checkable) item.toggle(); item.triggered() }
    hoverEnabled: true
    // Deepin's bundled icons live in launchpad-icon's image provider (the same
    // source D.DciIcon uses). Set this for those names instead of letting
    // Kirigami.Icon look them up in the system icon theme.
    property bool useBundledIcon: false
    implicitWidth: (contentItem ? contentItem.implicitWidth : 0) + leftPadding + rightPadding
    implicitHeight: Math.max(34, contentItem ? contentItem.implicitHeight : 34)
    leftPadding: 14
    rightPadding: 14
    topPadding: 0
    bottomPadding: 0
    // Follow the system font (family + size), so this desktop menu scales
    // together with the rest of the desktop instead of a fixed mobile size.
    font: Kirigami.Theme.defaultFont

    readonly property bool isDark: D.DTK.dark
    readonly property color contentColor: isDark ? Qt.rgba(1, 1, 1, 0.902) : "#000000"
    readonly property color primaryColor: isDark ? "#277AF7" : "#3482FF"
    readonly property color washColor: isDark ? "#ffffff" : "#000000"

    // MiuixIndication animated overlay alpha.
    property real overlayAlpha: 0
    property bool _pressed: false
    property bool _hoveredNow: false

    function _targetAlpha() {
        let a = 0
        if (item.hovered || item._hoveredNow)
            a += 0.08
        if (item._pressed)
            a += 0.10
        return Math.min(1, a)
    }
    function _animate(springK: real, damp: real) {
        const target = _targetAlpha()
        overlayAnim.stop()
        overlayAnim.spring = springK
        overlayAnim.damping = damp
        overlayAnim.from = item.overlayAlpha
        overlayAnim.to = target
        overlayAnim.restart()
    }

    // PressEnterSpring 0.99/0.15s; PressExitSpring 0.99/0.30s.
    SpringAnimation {
        id: overlayAnim
        target: item
        property: "overlayAlpha"
        mass: 1
        epsilon: 0.0005
    }
    // MiuixIndication holds the press highlight for 200ms after release.
    Timer {
        id: releaseHold
        interval: 200
        onTriggered: {
            if (!item.down) {
                item._pressed = false
                item._animate(14, 0.99)
            }
        }
    }
    onDownChanged: {
        if (down) {
            releaseHold.stop()
            _pressed = true
            _animate(60, 0.99)
        } else if (_pressed) {
            releaseHold.restart()
        }
    }
    onHoveredChanged: {
        _hoveredNow = hovered
        _animate(hovered ? 5.0 : 36.0, hovered ? 1.0 : 0.96)
    }

    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: Math.max(34, row.implicitHeight)

        RowLayout {
            id: row
            anchors.fill: parent
            spacing: 8

            // Theme icons (system-reboot/system-suspend/... use KDE's
            // currentColor SVGs) must go through Kirigami.Icon's colour-scheme
            // aware loader; the launchpad-icon provider renders them blank.
            D.DciIcon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                Layout.alignment: Qt.AlignVCenter
                visible: item.useBundledIcon && item.icon.name !== ""
                name: item.icon.name
                sourceSize: Qt.size(18, 18)
                opacity: item.enabled ? 1.0 : 0.4
            }
            Kirigami.Icon {
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
                Layout.alignment: Qt.AlignVCenter
                visible: !item.useBundledIcon && item.icon.name !== ""
                source: item.icon.name
                opacity: item.enabled ? 1.0 : 0.4
            }
            Label {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: item.text
                font: item.font
                elide: Text.ElideRight
                maximumLineCount: 1
                color: !item.enabled
                    ? Qt.rgba(item.contentColor.r, item.contentColor.g, item.contentColor.b, 0.4)
                    : (item.checked ? item.primaryColor : item.contentColor)
            }
            Label {
                Layout.preferredWidth: 14
                Layout.alignment: Qt.AlignVCenter
                horizontalAlignment: Text.AlignHCenter
                text: "✓"
                opacity: item.checked ? 1 : 0
                color: item.checked ? item.primaryColor : "transparent"
                font: item.font
            }
        }
    }
    background: Item {
        implicitWidth: 200
        implicitHeight: 34

        Rectangle {
            x: 5
            y: 0
            width: Math.max(0, item.width - 10)
            height: item.height
            radius: 12
            antialiasing: true
            color: item.washColor
            opacity: item.overlayAlpha
        }
    }
}
