// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import plasma.applet.org.kde.plasma.launchpad.skyler

Dialog {
    id: dialog
    title: "Launchpad Debug Options"
    standardButtons: Dialog.Close
    contentItem: ColumnLayout {
        CheckBox { text: "Item bounding boxes"; checked: DebugHelper.itemBoundingEnabled; onToggled: DebugHelper.itemBoundingEnabled = checked }
        CheckBox { text: "Avoid hiding window"; checked: DebugHelper.avoidHideWindow; onToggled: DebugHelper.avoidHideWindow = checked }
        CheckBox { text: "Avoid launching apps"; checked: DebugHelper.avoidLaunchApp; onToggled: DebugHelper.avoidLaunchApp = checked }
    }
}
