// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Window
import QtQuick.Controls as QQC
import org.kde.kirigami as Kirigami
import launchpad.compat 1.0 as D

// Win11-style app tooltip: just the app title and description, no icon.
// A single self-drawn rounded card replaces the platform background so the
// tooltip never ends up with a second layer or a mismatched padding box.
// Every delegate owns its own instance instead of sharing the attached
// ToolTip singleton (which used to leave every tile showing item 0).
QQC.ToolTip {
    id: control
    property string title: ""
    property string description: ""
    // Many .desktop files repeat the app name in Comment; don't show it twice.
    readonly property string body: control.description.trim() === control.title.trim()
        ? "" : control.description
    readonly property real maxTextWidth: Math.round(Kirigami.Units.gridUnit * 14)
    readonly property bool darkTheme: D.DTK.dark
    readonly property Item anchorItem: parent ? parent : null
    readonly property color textColor: D.DTK.textColor

    delay: 450
    timeout: 6000
    closePolicy: QQC.Popup.CloseOnEscape | QQC.Popup.CloseOnPressOutsideParent | QQC.Popup.CloseOnReleaseOutsideParent

    // mapToItem() has no change signal, so a binding that only calls it would
    // keep the position captured while an ancestor transform was still moving
    // (e.g. the Frequently Used page slide), leaving the tooltip offset after
    // the page settles. Tick every frame while visible to refresh the bindings.
    property int _positionTick: 0
    FrameAnimation {
        running: control.visible
        onTriggered: control._positionTick++
    }

    leftPadding: 12
    rightPadding: 12
    topPadding: 8
    bottomPadding: 8

    // Natural text width up to the cap, so short titles stay compact and long
    // descriptions wrap instead of stretching across the whole window.
    readonly property real textWidth: Math.min(control.maxTextWidth,
        Math.max(titleMetrics.advanceWidth, Math.min(descriptionMetrics.advanceWidth, control.maxTextWidth)))

    implicitWidth: Math.ceil(control.textWidth) + leftPadding + rightPadding
    implicitHeight: contentItem.implicitHeight + topPadding + bottomPadding

    // Keep the tooltip inside the window: centered over the tile when there is
    // room, nudged back inside at the edges, and flipped above the tile when
    // there is no space below it.
    x: {
        control._positionTick
        if (!anchorItem)
            return 0
        const win = anchorItem.Window.window
        const winWidth = win ? win.width : 0
        const wp = anchorItem.mapToItem(null, 0, 0)
        const centered = wp.x + (anchorItem.width - implicitWidth) / 2
        if (winWidth <= 0)
            return Math.round(centered - wp.x)
        const clamped = Math.max(8, Math.min(winWidth - implicitWidth - 8, centered))
        return Math.round(clamped - wp.x)
    }
    y: {
        control._positionTick
        if (!anchorItem)
            return 0
        const win = anchorItem.Window.window
        const winHeight = win ? win.height : 0
        const wp = anchorItem.mapToItem(null, 0, 0)
        const below = wp.y + anchorItem.height + 6
        if (winHeight > 0 && below + implicitHeight > winHeight - 8)
            return Math.round(-implicitHeight - 6)
        return Math.round(below - wp.y)
    }

    TextMetrics {
        id: titleMetrics
        font: titleLabel.font
        text: control.title
    }
    TextMetrics {
        id: descriptionMetrics
        font: descriptionLabel.font
        text: control.body
    }

    contentItem: Column {
        id: tooltipColumn
        spacing: descriptionLabel.visible ? 2 : 0

        Text {
            id: titleLabel
            width: control.textWidth
            text: control.title
            color: control.textColor
            font.family: Kirigami.Theme.defaultFont.family
            font.pointSize: Math.max(1, Kirigami.Theme.defaultFont.pointSize - 1)
            font.weight: Font.DemiBold
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        Text {
            id: descriptionLabel
            visible: control.description.length > 0
            width: control.textWidth
            text: control.description
            color: control.textColor
            opacity: 0.72
            font.family: Kirigami.Theme.defaultFont.family
            font.pointSize: Math.max(1, Kirigami.Theme.defaultFont.pointSize - 2)
            font.weight: Font.Light
            wrapMode: Text.WordWrap
            elide: Text.ElideNone
            maximumLineCount: 2
        }
    }

    background: Kirigami.ShadowedRectangle {
        radius: 8
        color: D.DTK.tooltipBackground
        border.width: 1
        border.color: D.DTK.border
        shadow.size: 10
        shadow.yOffset: 2
        shadow.color: Qt.rgba(0, 0, 0, control.darkTheme ? 0.45 : 0.18)
    }
}
