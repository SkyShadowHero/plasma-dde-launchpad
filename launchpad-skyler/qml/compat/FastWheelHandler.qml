// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import org.kde.kirigami as Kirigami

// Shared wheel handling for every scrollable surface, matching
// Animated-plasma-task's Win11StartMenu.qml FastWheelHandler: Kirigami's
// animated Flickable scrolling (including touchpad inertia) with the same
// step size Plasma's classic views use.
Kirigami.WheelHandler {
    filterMouseEvents: true
    horizontalStepSize: 20 * Qt.styleHints.wheelScrollLines
    verticalStepSize: 20 * Qt.styleHints.wheelScrollLines
}
