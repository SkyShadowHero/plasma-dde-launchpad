// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import launchpad.compat 1.0 as D

// 1:1 Miuix GlassDropdownPopup port, built on a plain Popup (never QtQuick Menu,
// whose KDE desktop style overrides contentItem and position).
//   * arc geometry: size 0.8/0.35s in, 0.8/0.22s out; position 0.8/0.22s in,
//     0.8/0.35s out; start width 0.69, height ratio 0.2; radius 4 -> 24
//   * fade 50ms linear in / 200ms linear out; exit blur 30dp over 200ms
//   * PopupViewGlass 60dp backdrop blur + tint, Axial bloom edge stroke,
//     GlassShadow Regular (black 5%, y 2, reach 64, dispersion 0.5)
Popup {
    id: menu

    popupType: Popup.Item
    modal: false
    dim: false
    focus: true
    padding: 0
    margins: 0
    topMargin: 0
    bottomMargin: 0
    leftMargin: 0
    rightMargin: 0
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    // Anchor point in window scene coordinates (pointer or delegate position).
    property real anchorX: 0
    property real anchorY: 0
    // Item sampled for frosted glass (must not contain the menu itself).
    property Item backdropItem: null
    // The Plasma window's own card surface, exposed by the launcher backdrop.
    // It supplies the opaque background the content blur is layered over.
    readonly property Item windowBackgroundItem:
        backdropItem && typeof backdropItem.windowBackgroundItem !== "undefined"
            ? backdropItem.windowBackgroundItem : null
    readonly property bool hasBackdrop:
        backdropItem !== null || windowBackgroundItem !== null
    // Extra safe-area margins around the popup window edges.
    property real safeMargin: 12

    property var _bound: []
    property var _rows: []
    property bool closing: false
    property real sizeP: 0
    property real positionP: 0
    property real fade: 0
    property real sharpness: 1
    property real enterGuard: 0
    property real exitGuard: 0

    property real endWidth: 200
    property real endHeight: 88
    // Per-menu width limits: context/power menus use the Miuix 200-288px
    // range, while compact custom menus (letter grid, ...) can be narrower.
    property real contentMinWidth: 200
    property real contentMaxWidth: 288
    // 0 = choose by anchor position, 1 = always grow right, -1 = always left.
    property int expandDirection: 0
    property real finalX: 0
    property real finalY: 0
    property bool expandRight: true
    property bool alignTop: true

    readonly property bool isDark: D.DTK.dark
    readonly property color surfaceColor: isDark ? "#242424" : "#ffffff"

    // Miuix arcFrame() geometry.
    readonly property real fraction: Math.max(0, 0.69 + 0.31 * sizeP)
    readonly property real frameWidth: Math.max(0.01, endWidth * fraction)
    readonly property real frameHeight: {
        const r = 0.2 + (endHeight / Math.max(1, endWidth) - 0.2) * sizeP
        return Math.max(0.01, r * frameWidth)
    }
    readonly property real frameRadius: 4 + 20 * sizeP
    readonly property real startWidth: endWidth * 0.69
    readonly property real startHeight: startWidth * 0.2
    readonly property real startCenterX: expandRight
        ? finalX + startWidth / 2
        : finalX + endWidth - startWidth / 2
    readonly property real startCenterY: {
        const minY = finalY + startHeight / 2
        const maxY = Math.max(minY, finalY + endHeight - startHeight / 2)
        if (anchorY > finalY && anchorY < finalY + endHeight)
            return Math.max(minY, Math.min(maxY, anchorY))
        return alignTop ? minY : maxY
    }
    readonly property real centerX: startCenterX + (finalX + endWidth / 2 - startCenterX) * positionP
    readonly property real centerY: startCenterY + (finalY + endHeight / 2 - startCenterY) * positionP
    readonly property real cardX: centerX - frameWidth / 2
    readonly property real cardY: centerY - frameHeight / 2
    readonly property real panelOpacity: (!closing && sizeP <= 0.1) ? 0 : fade
    // Glass surface first, labels second. Driven from the menu clock instead
    // of sizeP: the card's spring is already ~95% expanded by the time the
    // text starts, and the labels get their own short fade + slide-up.
    property real rowReveal: 0

    x: 0
    y: 0
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0

    function _collectRows() {
        // Merge any declared items that Popup still tracks in contentData into
        // our stable row list. Never drop items already collected.
        const known = menu._rows.slice()
        for (let i = 0; i < menu.contentData.length; ++i) {
            const it = menu.contentData[i]
            // contentData also holds the menu's non-visual children (e.g. the
            // FrameAnimation, which has a `triggered` signal too). Only real
            // Items can be laid out as rows.
            if (it && typeof it.triggered !== "undefined"
                    && typeof it.width !== "undefined"
                    && known.indexOf(it) < 0)
                known.push(it)
        }
        menu._rows = known
    }

    function _winSize() {
        const w = menu.contentItem ? menu.contentItem.Window.window : null
        if (w && w.width > 0)
            return Qt.size(w.width, w.height)
        if (menu.backdropItem && menu.backdropItem.height > 0)
            return Qt.size(menu.backdropItem.width, menu.backdropItem.height)
        return Qt.size(1920, 1080)
    }

    function refreshMetrics() {
        _collectRows()
        let maxW = menu.contentMinWidth
        let totalH = 0
        const src = col ? col.children : []
        const count = src.length > 0 ? src.length : menu._rows.length
        const items = src.length > 0 ? src : menu._rows
        for (let i = 0; i < items.length; ++i) {
            const it = items[i]
            if (!it || typeof it.triggered === "undefined" || !it.visible)
                continue
            totalH += (it.implicitHeight > 0 ? it.implicitHeight : 34)
            maxW = Math.max(maxW, it.implicitWidth)
        }
        menu.endWidth = Math.max(menu.contentMinWidth,
                                 Math.min(menu.contentMaxWidth, Math.ceil(maxW)))
        const winH = _winSize().height
        const capH = Math.max(52, winH - 24)
        menu.endHeight = Math.min(capH, Math.max(52, totalH + 16))
    }

    function _attachRows() {
        _collectRows()
        for (let i = 0; i < menu._rows.length; ++i) {
            const it = menu._rows[i]
            if (!it)
                continue
            if (typeof it.width === "undefined")
                continue
            if (it.parent !== col)
                it.parent = col
            it.width = Qt.binding(function() { return menu.endWidth })
            if (menu._bound.indexOf(it) < 0) {
                menu._bound.push(it)
                it.triggered.connect(function() { menu.close() })
            }
        }
        refreshMetrics()
    }

    // placeGlassPopup() for a zero-size pointer anchor (scene coordinates).
    function computePlacement() {
        const ws = _winSize()
        const winW = ws.width
        const winH = ws.height
        const margin = menu.safeMargin
        const w = menu.endWidth
        const h = menu.endHeight
        const expandRight = menu.expandDirection !== 0
            ? menu.expandDirection > 0
            : menu.anchorX <= winW / 2
        let left = expandRight ? menu.anchorX : menu.anchorX - w
        left = Math.max(margin, Math.min(Math.max(margin, winW - w - margin), left))
        const minTop = margin
        const below = winH - margin - menu.anchorY
        const above = menu.anchorY - minTop
        const alignTop = h <= below || below >= above
        const wanted = alignTop ? menu.anchorY : menu.anchorY - h
        const top = Math.max(minTop, Math.min(Math.max(minTop, winH - h - margin), wanted))
        menu.finalX = left
        menu.finalY = top
        menu.expandRight = expandRight
        menu.alignTop = alignTop
    }

    function popup(anchorItem, offsetX, offsetY) {
        if (anchorItem && anchorItem.mapToItem) {
            // Map into window scene coordinates (null target = scene root).
            const p = anchorItem.mapToItem(null,
                offsetX !== undefined ? offsetX : 0,
                offsetY !== undefined ? offsetY : 0)
            menu.anchorX = p.x
            menu.anchorY = p.y
        }
        open()
    }


    function _folme(tSec, zeta, responseSec) {
        if (tSec <= 0)
            return 0
        const wn = 2 * Math.PI / responseSec
        const wd = wn * Math.sqrt(Math.max(0, 1 - zeta * zeta))
        const e = Math.exp(-zeta * wn * tSec)
        return 1 - e * (Math.cos(wd * tSec) + (zeta * wn / wd) * Math.sin(wd * tSec))
    }

    property bool _animating: false
    property double _startMs: 0
    property real _sizeFrom: 0
    property real _posFrom: 0
    property real _fadeFrom: 0
    property real _sharpFrom: 1
    property real _rowFrom: 0

    onAboutToShow: {
        leftMargin = 0; rightMargin = 0; topMargin = 0; bottomMargin = 0
        refreshMetrics()
        computePlacement()
        closing = false
        _attachRows()
        Qt.callLater(function() { menu._attachRows(); menu.computePlacement() })
        sizeP = 0
        positionP = 0
        fade = 0
        sharpness = 1
        rowReveal = 0
        blurOutAnim.stop()
        _sizeFrom = 0
        _posFrom = 0
        _fadeFrom = 0
        _rowFrom = 0
        _startMs = Date.now()
        _animating = true
    }
    onAboutToHide: {
        closing = true
        blurOutAnim.stop()
        _sizeFrom = menu.sizeP
        _posFrom = menu.positionP
        _fadeFrom = menu.fade
        _sharpFrom = menu.sharpness
        _rowFrom = menu.rowReveal
        _startMs = Date.now()
        _animating = true
        blurOutAnim.from = menu.sharpness; blurOutAnim.to = 0; blurOutAnim.start()
    }

    // Exact Miuix FolmeSpring curves evaluated on wall-clock time.
    // Enter: size 0.8/0.35s, position 0.8/0.22s, fade 50ms linear.
    // Exit:  size 0.8/0.22s, position 0.8/0.35s, fade 200ms linear.
    FrameAnimation {
        running: menu._animating
        onTriggered: {
            const t = (Date.now() - menu._startMs) / 1000.0
            if (!menu.closing) {
                menu.sizeP = menu._folme(t, 0.8, 0.35)
                menu.positionP = menu._folme(t, 0.8, 0.22)
                menu.fade = Math.min(1, t / 0.05)
                // Keep the labels hidden while the glass card expands, then
                // fade/slide them in after it has essentially settled.
                menu.rowReveal = Math.max(0, Math.min(1, (t - 0.22) / 0.16))
                if (t >= 0.6) {
                    menu.sizeP = 1
                    menu.positionP = 1
                    menu.fade = 1
                    menu.rowReveal = 1
                    menu._animating = false
                }
            } else {
                menu.sizeP = Math.max(0, menu._sizeFrom * (1 - menu._folme(t, 0.8, 0.22)))
                menu.positionP = Math.max(0, menu._posFrom * (1 - menu._folme(t, 0.8, 0.35)))
                menu.fade = menu._fadeFrom * Math.max(0, 1 - t / 0.2)
                menu.rowReveal = menu._rowFrom * Math.max(0, 1 - t / 0.2)
                if (t >= 0.25) {
                    menu.sizeP = 0
                    menu.positionP = 0
                    menu.fade = 0
                    menu.rowReveal = 0
                    menu._animating = false
                }
            }
        }
    }

    NumberAnimation { id: blurOutAnim; target: menu; property: "sharpness"; duration: 200; easing.type: Easing.Linear }

    enter: Transition {
        NumberAnimation { target: menu; property: "enterGuard"; from: 0; to: 1; duration: 380; easing.type: Easing.Linear }
    }
    exit: Transition {
        NumberAnimation { target: menu; property: "exitGuard"; from: 0; to: 1; duration: 220; easing.type: Easing.Linear }
    }

    Component.onCompleted: { _collectRows(); refreshMetrics(); Qt.callLater(menu._attachRows) }

    background: Item {}

    contentItem: Item {
        id: cardRoot
        // The popup's item fills the whole launcher window, so Qt's
        // CloseOnPressOutside never fires (every press is "inside"). Close
        // ourselves when the press lands outside the glass card; presses on
        // the card keep going to the rows above.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: false
            onPressed: mouse => {
                if (mouse.x < card.x || mouse.y < card.y
                        || mouse.x > card.x + card.width
                        || mouse.y > card.y + card.height)
                    menu.close()
            }
        }
        Item {
            id: card
            x: cardRoot.mapFromItem(null, menu.cardX, menu.cardY).x
            y: cardRoot.mapFromItem(null, menu.cardX, menu.cardY).y
            width: menu.frameWidth
            height: menu.frameHeight
            opacity: menu.panelOpacity
            layer.enabled: menu.sharpness < 0.999
            layer.effect: MultiEffect {
                blurEnabled: true
                blur: 1 - menu.sharpness
                blurMax: 30
                autoPaddingEnabled: false
                maskEnabled: false
            }

            // GlassShadow Regular.
            ShaderEffect {
                x: -64
                y: -64
                width: card.width + 128
                height: card.height + 128
                property vector4d in_size: Qt.vector4d(Math.max(1, card.width), Math.max(1, card.height), Math.max(0, menu.frameRadius), 64)
                property vector4d in_shadowOffset: Qt.vector4d(0, 2, 0, 0)
                property vector4d in_shadowShape: Qt.vector4d(64, 0.5, 0, 0)
                property vector4d in_shadowColor: Qt.vector4d(0, 0, 0, 0.05)
                fragmentShader: "shaders/glass_shadow.frag.qsb"
            }

            // Rounded blur mask (1x1 opaque alpha prevents pre-blur bleed outside card).
            Item {
                id: blurMask
                visible: false
                layer.enabled: true
                anchors.fill: parent
                Rectangle {
                    anchors.fill: parent
                    radius: Math.max(0, menu.frameRadius)
                    color: "white"
                    antialiasing: true
                }
            }

            // Card base colour. Kept opaque so the blurred content always has
            // a backdrop to composite over, even when the launcher window
            // itself does not paint a custom background.
            Rectangle {
                anchors.fill: parent
                radius: Math.max(0, menu.frameRadius)
                color: menu.surfaceColor
                antialiasing: true
            }

            // MultiEffect blurs its whole source item, which would squash the
            // entire launcher into the menu card. Crop the exact area behind
            // the card first, then blur that texture.
            ShaderEffectSource {
                id: backgroundBlurSource
                anchors.fill: parent
                sourceItem: menu.windowBackgroundItem
                visible: false
                live: true
                sourceRect: {
                    if (!sourceItem)
                        return Qt.rect(0, 0, 0, 0)
                    // Mapping cardRoot with card.x/card.y makes this binding
                    // follow the card's open/close animation.
                    const p = cardRoot.mapToItem(sourceItem, card.x, card.y)
                    return Qt.rect(p.x, p.y, card.width, card.height)
                }
            }

            ShaderEffectSource {
                id: backdropBlurSource
                anchors.fill: parent
                sourceItem: menu.backdropItem
                visible: false
                live: true
                sourceRect: {
                    if (!sourceItem)
                        return Qt.rect(0, 0, 0, 0)
                    const p = cardRoot.mapToItem(sourceItem, card.x, card.y)
                    return Qt.rect(p.x, p.y, card.width, card.height)
                }
            }

            MultiEffect {
                anchors.fill: parent
                source: backgroundBlurSource
                visible: menu.windowBackgroundItem !== null
                blurEnabled: true
                blur: 1.0
                blurMax: 60
                blurMultiplier: 1.0
                saturation: 1.5
                brightness: menu.isDark ? 0.0 : 0.05
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: blurMask
            }

            MultiEffect {
                anchors.fill: parent
                source: backdropBlurSource
                visible: menu.backdropItem !== null
                blurEnabled: true
                blur: 1.0
                blurMax: 60
                blurMultiplier: 1.0
                saturation: 1.5
                brightness: menu.isDark ? 0.0 : 0.05
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: blurMask
            }

            // PopupViewGlass tint sheet.
            Rectangle {
                anchors.fill: parent
                radius: Math.max(0, menu.frameRadius)
                color: menu.hasBackdrop
                    ? (menu.isDark ? Qt.rgba(0.10, 0.10, 0.10, 0.32) : Qt.rgba(1, 1, 1, 0.56))
                    : menu.surfaceColor
                antialiasing: true
            }
            Rectangle {
                anchors.fill: parent
                radius: Math.max(0, menu.frameRadius)
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0.0; color: menu.isDark ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(1, 1, 1, 0.36) }
                    GradientStop { position: 0.5; color: menu.isDark ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(1, 1, 1, 0.12) }
                    GradientStop { position: 1.0; color: menu.isDark ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.22) }
                }
            }

            // Rows rendered from settled layout scaled by fraction.
            Item {
                id: rowsWrap
                x: 0
                y: 0
                width: menu.endWidth
                height: menu.endHeight
                scale: menu.fraction
                transformOrigin: Item.TopLeft
                opacity: menu.rowReveal
                clip: true

                Column {
                    id: col
                    x: 0
                    y: 8 + (menu.closing ? 0 : (1 - menu.rowReveal) * 6)
                    width: menu.endWidth
                    spacing: 0
                    onChildrenChanged: Qt.callLater(menu.refreshMetrics)
                    onImplicitHeightChanged: Qt.callLater(menu.refreshMetrics)
                }
            }

            // Bloom edge stroke (Axial peak).
            ShaderEffect {
                anchors.fill: parent
                property vector4d in_size: Qt.vector4d(Math.max(1, width), Math.max(1, height), Math.max(0, menu.frameRadius), menu.isDark ? 2.3 : 2.6)
                property vector4d in_stroke: Qt.vector4d(0.8, menu.isDark ? 0.08 : 0.05, 1.0, 0)
                property vector4d in_light1: Qt.vector4d(0.0, -0.3713906764, -0.9284766909, 0.6)
                property vector4d in_light2: menu.isDark
                    ? Qt.vector4d(0.0, 0.5703145725, -0.8214531639, 0.25)
                    : Qt.vector4d(0.0, 0.4472135955, -0.8944271910, 0.35)
                property vector4d axis1: Qt.vector4d(0.0, -1.0, 0, 0)
                property vector4d axis2: Qt.vector4d(0.0, 1.0, 0, 0)
                fragmentShader: "shaders/glass_stroke.frag.qsb"
            }
        }
    }

}
