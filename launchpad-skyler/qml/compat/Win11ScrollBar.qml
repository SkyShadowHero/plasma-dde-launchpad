// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import org.kde.kirigami as Kirigami

// Win11-style overlay scrollbar copied from Animated-plasma-task's
// Win11StartMenu SmallScrollBar: no track, a short 4px rounded stub that
// fades in while scrolling or when the pointer reaches the edge, stretches
// on press and can be dragged.
Item {
    id: bar
    property Flickable flickable: null
    property int thickness: 4
    // Set by views that host the bar inside a grid container.
    property bool active: true

    readonly property bool darkTheme: DTK.dark
    // Match Flickable's own scroll range exactly. Adding bottomMargin here
    // used to leave the thumb a few pixels past the real end and made the
    // list snap back when the pointer was released.
    // ListView re-bases contentHeight on originY once off-screen rows are
    // released: when scrolled to the end contentHeight shrinks by originY, so
    // contentHeight - height alone stopped short of the real bottom. Add the
    // origin back to get the same range the view itself scrolls to.
    readonly property real originOffset: bar.flickable
        ? Math.max(0, bar.flickable.originY || 0)
        : 0
    readonly property real maxOffset: bar.flickable
        ? Math.max(0, bar.flickable.contentHeight + bar.originOffset - bar.flickable.height)
        : 0
    readonly property bool needed: bar.maxOffset > 0.5
    readonly property int thumbLength: Math.round(Kirigami.Units.gridUnit * 2.6)
    property real grow: thumbArea.pressed ? 1 : 0
    Behavior on grow {
        NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
    }
    readonly property real thumbStretch: 1 + 0.2 * bar.grow
    readonly property real thumbBaseHeight: Math.min(bar.thumbLength, bar.height)
    readonly property real thumbHeight: bar.thumbBaseHeight * bar.thumbStretch
    readonly property real scrollProgress: bar.maxOffset > 0
        ? Math.max(0, Math.min(1, bar.flickable.contentY / Math.max(1, bar.maxOffset)))
        : 0

    width: bar.thickness
    implicitWidth: bar.thickness
    visible: bar.active && bar.needed

    property bool scrolling: false
    Timer {
        id: scrollHideTimer
        interval: 700
        onTriggered: bar.scrolling = false
    }
    Connections {
        target: bar.flickable
        function onContentYChanged(): void {
            bar.scrolling = true
            scrollHideTimer.restart()
        }
        function onMovementEnded(): void {
            scrollHideTimer.restart()
        }
    }

    readonly property bool revealed: bar.active && bar.needed
        && (bar.scrolling
            || (bar.flickable && bar.flickable.movingVertically)
            || revealArea.containsMouse || thumbArea.containsMouse
            || thumbArea.pressed)
    opacity: bar.revealed ? 1 : 0
    Behavior on opacity {
        NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
    }

    Rectangle {
        id: thumb
        width: bar.width
        height: bar.thumbHeight
        y: bar.scrollProgress * (bar.height - bar.thumbBaseHeight)
            + bar.thumbBaseHeight / 2 - thumb.height / 2
        radius: width / 2
        color: thumbArea.pressed
            ? (bar.darkTheme ? Qt.rgba(1, 1, 1, 0.62) : Qt.rgba(0, 0, 0, 0.55))
            : (bar.darkTheme ? Qt.rgba(1, 1, 1, 0.45) : Qt.rgba(0, 0, 0, 0.34))
        Behavior on color {
            ColorAnimation { duration: 140; easing.type: Easing.OutCubic }
        }
    }

    // Wide hover strip along the right edge so the pointer reaching the edge
    // reveals the bar without needing to hit the 4px stub.
    MouseArea {
        id: revealArea
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Math.round(Kirigami.Units.gridUnit * 1.2)
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        enabled: bar.active && bar.needed
    }

    MouseArea {
        id: thumbArea
        anchors.fill: parent
        anchors.leftMargin: -6
        hoverEnabled: true
        enabled: bar.active && bar.visible

        property real pressY: 0
        property real pressGrab: 0
        property bool dragging: false

        function beginDrag(pointerY: real): void {
            const track = Math.max(1, bar.height - bar.thumbBaseHeight)
            const thumbTop = bar.scrollProgress * track
            pressY = pointerY
            pressGrab = Math.max(0, Math.min(bar.thumbBaseHeight, pointerY - thumbTop))
            dragging = false
        }
        function updateDrag(pointerY: real): void {
            if (!bar.flickable)
                return
            if (!dragging) {
                if (Math.abs(pointerY - pressY) < 3)
                    return
                dragging = true
            }
            // Map the pointer's absolute position to the thumb track: holding
            // the stub anywhere and dragging to either end reaches 0% / 100%
            // reliably instead of stopping short by the grabbed offset.
            const track = Math.max(1, bar.height - bar.thumbBaseHeight)
            const thumbTop = Math.max(0, Math.min(track, pointerY - pressGrab))
            if (thumbTop <= 0.5) {
                // Let the view resolve its own real beginning (sections,
                // margins and lazily laid out rows can make contentHeight a
                // few pixels different from the visual end).
                bar.flickable.contentY = 0
                return
            }
            if (thumbTop >= track - 0.5) {
                // Set the offset directly: positionViewAtEnd() schedules a
                // deferred reposition that applied after release and made
                // the list jump back up a little.
                bar.flickable.contentY = bar.maxOffset
                return
            }
            bar.flickable.contentY = (thumbTop / track) * bar.maxOffset
        }

        onPressed: mouse => thumbArea.beginDrag(mouse.y)
        onPositionChanged: mouse => {
            if (thumbArea.pressed)
                thumbArea.updateDrag(mouse.y)
        }
        onReleased: {
            thumbArea.dragging = false
        }
        onCanceled: {
            thumbArea.dragging = false
        }
    }

    // Wheel over the thin bar uses the same handler/step as the surface, so
    // the speed no longer changes depending on what is under the pointer.
    FastWheelHandler {
        target: bar.flickable
    }
}
