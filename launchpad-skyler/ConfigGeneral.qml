// SPDX-FileCopyrightText: 2026 SkyShadowHero
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid

// Standard KCM page built only from QtQuick.Controls / Kirigami defaults so
// every checkbox, spin box and button follows the user's system style/theme.
KCM.SimpleKCM {
    id: root

    property bool cfg_hideOnWindowDeactivate: Plasmoid.configuration.hideOnWindowDeactivate
    property bool cfg_centerPopup: Plasmoid.configuration.centerPopup
    property bool cfg_searchByDesktopId: Plasmoid.configuration.searchByDesktopId
    property bool cfg_autoRecommend: Plasmoid.configuration.autoRecommend
    property string cfg_currentFrame: Plasmoid.configuration.currentFrame
    property int cfg_cardSize: Plasmoid.configuration.cardSize > 0
        ? Math.max(64, Math.min(128, Plasmoid.configuration.cardSize)) : 100
    property bool cfg_showRecentlyOpened: Plasmoid.configuration.showRecentlyOpened !== false
    property bool cfg_showNewAppIndicator: Plasmoid.configuration.showNewAppIndicator !== false

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        CheckBox {
            text: i18nc("@option:check", "Open the launcher centred on the screen edge")
            checked: cfg_centerPopup
            onToggled: cfg_centerPopup = checked
        }
        CheckBox {
            text: i18nc("@option:check", "Hide launcher when it loses focus")
            checked: cfg_hideOnWindowDeactivate
            onToggled: cfg_hideOnWindowDeactivate = checked
        }
        CheckBox {
            text: i18nc("@option:check", "Allow searching by desktop file ID")
            checked: cfg_searchByDesktopId
            onToggled: cfg_searchByDesktopId = checked
        }
        CheckBox {
            text: i18nc("@option:check", "Disable automatic recommendations in Frequently Used")
            checked: !cfg_autoRecommend
            onToggled: cfg_autoRecommend = !checked
        }
        CheckBox {
            text: i18nc("@option:check", "Show Recently Opened")
            checked: cfg_showRecentlyOpened
            onToggled: cfg_showRecentlyOpened = checked
        }
        CheckBox {
            text: i18nc("@option:check", "Show indicator dot on newly installed applications")
            checked: cfg_showNewAppIndicator
            onToggled: cfg_showNewAppIndicator = checked
        }
        RowLayout {
            Label {
                text: i18nc("@label:spinbox", "App card size:")
            }
            SpinBox {
                from: 64
                to: 128
                stepSize: 4
                value: cfg_cardSize
                onValueModified: cfg_cardSize = value
            }
            Label {
                text: i18nc("@info:unit", "px")
            }
        }
        Item { Layout.fillHeight: true }
    }
}
