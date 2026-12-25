// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15

// DDE-style search box with a visible rounded pill background and bundled
// DDE search / clear glyphs.
TextField {
    id: control
    property string placeholder: ""
    // Focus is given to the field when the launcher opens so typing works
    // immediately, but it should not look active until something is typed
    // (including IME preedit text).
    readonly property bool hasInput: control.text !== "" || control.preeditText !== ""
    property bool editting: control.activeFocus && control.hasInput
    property var backgroundColor: null
    signal navigationRequested(int dx, int dy)

    readonly property bool darkTheme: DTK.dark

    color: DTK.textColor
    placeholderTextColor: DTK.textSecondary
    placeholderText: control.placeholder
    font.pixelSize: 14
    verticalAlignment: TextInput.AlignVCenter
    leftPadding: 38
    rightPadding: 36
    topPadding: 0
    bottomPadding: 0
    implicitHeight: 32
    leftInset: 0
    rightInset: 0
    topInset: 0
    bottomInset: 0
    cursorVisible: control.activeFocus && control.hasInput

    background: Rectangle {
        implicitHeight: control.implicitHeight
        radius: height / 2
        color: control.backgroundColor && control.backgroundColor.color !== undefined
            ? control.backgroundColor.color
            : (control.editting ? DTK.fieldFillFocus : DTK.fieldFill)
        // Always outlined; the outline only switches to the accent colour once
        // the field is focused and actually being typed into.
        border.width: 1
        border.color: control.editting ? DTK.accent : DTK.border
    }

    Keys.onPressed: event => {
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
                control.forceActiveFocus()
            }
        }
    }
}
