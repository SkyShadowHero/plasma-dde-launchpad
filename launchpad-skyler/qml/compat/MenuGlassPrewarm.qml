// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick
import QtQuick.Effects

// Renders the same effect stack used by Menu.qml once at a tiny size.
// Otherwise the first context-menu open has to compile the MultiEffect and
// glass shader pipelines on the UI thread, which shows up as a visible hitch.
Item {
    id: root

    width: 1
    height: 1
    // Non-zero so the scene graph still renders the warm-up item; at 1x1 the
    // tinted pixel is imperceptible.
    opacity: 0.01

    Rectangle {
        id: sample
        anchors.fill: parent
        color: "#808080"
    }

    Item {
        id: maskSource
        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            anchors.fill: parent
            radius: Math.min(width, height) / 2
            color: "white"
        }
    }

    ShaderEffectSource {
        id: croppedSource
        anchors.fill: parent
        sourceItem: sample
        sourceRect: Qt.rect(0, 0, root.width, root.height)
        live: true
        visible: false
    }

    // Same variant as the two backdrop MultiEffects in Menu.qml.
    MultiEffect {
        anchors.fill: parent
        source: croppedSource
        blurEnabled: true
        blur: 1.0
        blurMax: 60
        blurMultiplier: 1.0
        saturation: 1.5
        brightness: 0.05
        autoPaddingEnabled: false
        maskEnabled: true
        maskSource: maskSource
    }

    // Same variant as the card layer effect used during the close animation.
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            blurEnabled: true
            blur: 1.0
            blurMax: 30
            autoPaddingEnabled: false
            maskEnabled: false
        }

        Rectangle {
            anchors.fill: parent
            color: "#808080"
        }
    }

    ShaderEffect {
        anchors.fill: parent
        property vector4d in_size: Qt.vector4d(1, 1, 1, 64)
        property vector4d in_shadowOffset: Qt.vector4d(0, 2, 0, 0)
        property vector4d in_shadowShape: Qt.vector4d(64, 0.5, 0, 0)
        property vector4d in_shadowColor: Qt.vector4d(0, 0, 0, 0.05)
        fragmentShader: "shaders/glass_shadow.frag.qsb"
    }

    ShaderEffect {
        anchors.fill: parent
        property vector4d in_size: Qt.vector4d(1, 1, 1, 2.3)
        property vector4d in_stroke: Qt.vector4d(0.8, 0.08, 1.0, 0)
        property vector4d in_light1: Qt.vector4d(0.0, -0.3713906764, -0.9284766909, 0.6)
        property vector4d in_light2: Qt.vector4d(0.0, 0.5703145725, -0.8214531639, 0.25)
        property vector4d axis1: Qt.vector4d(0.0, -1.0, 0, 0)
        property vector4d axis2: Qt.vector4d(0.0, 1.0, 0, 0)
        fragmentShader: "shaders/glass_stroke.frag.qsb"
    }
}
