// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Templates as T

// DDE-style search box with a visible rounded pill background and bundled
// DDE search / clear glyphs.
T.TextField {
    id: control
    property string placeholder: ""
    // Focus is given to the field when the launcher opens so typing works
    // immediately, but that automatic focus should not look active. Explicit
    // clicks/tab focus show the active state even before text is entered.
    readonly property bool hasInput: control.text !== "" || control.preeditText !== ""
    property bool userActivated: false
    property bool editting: control.activeFocus && (control.hasInput || control.userActivated)
    property var backgroundColor: null
    signal navigationRequested(int dx, int dy)

    readonly property bool darkTheme: DTK.dark

    color: DTK.textColor
    placeholderTextColor: DTK.textSecondary
    placeholderText: control.placeholder
    selectionColor: DTK.accent
    selectedTextColor: DTK.accentText
    font.pixelSize: 14
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    leftPadding: 38
    rightPadding: 36
    topPadding: 0
    bottomPadding: 0
    implicitHeight: 32
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    cursorVisible: control.editting
    // Keep the selection visible while the context menu temporarily takes
    // focus, so Cut/Copy/Delete act on the text the user right-clicked.
    persistentSelection: editMenu.visible

    // TextField's pressed signal is observational: it does not consume the
    // mouse event, so caret placement and text selection keep working.
    onPressed: control.userActivated = true
    onActiveFocusChanged: {
        if (!control.activeFocus) {
            control.userActivated = false
        } else if (control.focusReason === Qt.TabFocusReason
                   || control.focusReason === Qt.BacktabFocusReason) {
            control.userActivated = true
        }
    }

    function openContextMenu(x, y) {
        const win = control.Window.window
        if (!win || !win.contentItem)
            return
        if (editMenu.parent !== win.contentItem)
            editMenu.parent = win.contentItem
        const p = control.mapToItem(null, x, y)
        editMenu.anchorX = p.x
        editMenu.anchorY = p.y
        let backdrop = null
        let node = control.parent
        while (node) {
            if (node.objectName === "LauncherBleedItem") {
                backdrop = node
                break
            }
            node = node.parent
        }
        editMenu.backdropItem = backdrop
        control.userActivated = true
        editMenu.open()
    }

    background: Rectangle {
        implicitHeight: control.implicitHeight
        radius: height / 2
        color: control.backgroundColor && control.backgroundColor.color !== undefined
            ? control.backgroundColor.color
            : (control.editting ? DTK.fieldFillFocus : DTK.fieldFill)
        // Always outlined; the outline switches to the accent colour once the
        // field is active (typing, clicked or keyboard-focused).
        border.width: 1
        border.color: control.editting ? DTK.accent : DTK.border
    }

    // T.TextField does not draw placeholderText itself; the KDE style added a
    // separate placeholder item, so keep the same presentation here.
    Text {
        anchors.fill: parent
        anchors.leftMargin: control.leftPadding
        anchors.rightMargin: control.rightPadding
        verticalAlignment: Text.AlignVCenter
        text: control.placeholder
        color: control.placeholderTextColor
        font: control.font
        elide: Text.ElideRight
        visible: control.text.length === 0 && !control.preeditText
    }

    // Right-click is handled without covering the field, so left-click caret
    // placement and mouse selection continue to be handled by the TextField.
    TapHandler {
        acceptedButtons: Qt.RightButton
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onTapped: (eventPoint, button) => {
            control.openContextMenu(eventPoint.position.x, eventPoint.position.y)
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Menu) {
            const r = control.cursorRectangle
            control.openContextMenu(r.x + r.width, r.y + r.height)
            event.accepted = true
            return
        }
        let dx = 0
        let dy = 0
        switch (event.key) {
        case Qt.Key_Left: dx = -1; break
        case Qt.Key_Right: dx = 1; break
        case Qt.Key_Up: dy = -1; break
        case Qt.Key_Down: dy = 1; break
        default: return
        }
        // While a query is entered, arrows navigate the result grid and keep
        // the caret in the search box so typing can continue.
        if (control.text !== "") {
            control.navigationRequested(dx, dy)
            event.accepted = true
        }
    }

    // The text-editing menu uses the same Miuix glass surface as every other
    // launcher context menu.
    Menu {
        id: editMenu
        objectName: "SearchEditContextMenu"

        MenuItem {
            objectName: "SearchUndo"
            text: i18nc("@action:inmenu", "Undo")
            enabled: control.canUndo
            onTriggered: control.undo()
        }
        MenuItem {
            objectName: "SearchRedo"
            text: i18nc("@action:inmenu", "Redo")
            enabled: control.canRedo
            onTriggered: control.redo()
        }
        MenuItem {
            objectName: "SearchCut"
            text: i18nc("@action:inmenu", "Cut")
            enabled: control.selectedText.length > 0
            onTriggered: control.cut()
        }
        MenuItem {
            objectName: "SearchCopy"
            text: i18nc("@action:inmenu", "Copy")
            enabled: control.selectedText.length > 0
            onTriggered: control.copy()
        }
        MenuItem {
            objectName: "SearchPaste"
            text: i18nc("@action:inmenu", "Paste")
            enabled: control.canPaste
            onTriggered: control.paste()
        }
        MenuItem {
            objectName: "SearchDelete"
            text: i18nc("@action:inmenu", "Delete")
            enabled: control.selectedText.length > 0
            onTriggered: control.remove(control.selectionStart, control.selectionEnd)
        }
        MenuItem {
            objectName: "SearchSelectAll"
            text: i18nc("@action:inmenu", "Select All")
            enabled: control.text.length > 0
            onTriggered: control.selectAll()
        }

        onClosed: {
            if (control.visible && control.Window.window && control.Window.window.visible) {
                control.userActivated = true
                control.forceActiveFocus()
            }
        }
    }

    // The launcher hides its window rather than destroying the search field;
    // make sure an open menu does not stay open for the next launcher session.
    Connections {
        target: control.Window.window
        function onVisibleChanged() {
            const win = control.Window.window
            if (win && !win.visible)
                editMenu.close()
        }
    }

    DciIcon {
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 16
        height: 16
        name: "search"
        sourceSize: Qt.size(16, 16)
        opacity: 0.75
    }

    Item {
        id: clearButton
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        visible: control.text !== ""
        opacity: clearMouse.containsMouse ? 1.0 : 0.65
        DciIcon {
            anchors.centerIn: parent
            width: 14
            height: 14
            name: "edit-clear"
            sourceSize: Qt.size(14, 14)
        }
        MouseArea {
            id: clearMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                control.text = ""
                control.userActivated = true
                control.forceActiveFocus()
            }
        }
    }
}
