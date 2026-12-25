// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
// SPDX-FileCopyrightText: 2026 SkyShadowHero
//
// SPDX-License-Identifier: GPL-3.0-or-later
import QtQuick 2.15
import QtQml.Models 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import launchpad.compat 1.0 as D
import org.kde.plasma.plasmoid 2.0
import plasma.applet.org.kde.plasma.launchpad.skyler
import "."

Item {
    id: root
    property Item keyTabTarget: listView
    property Item nextKeyTabTarget
    signal folderClicked(string folderId, string folderName, point triggerPosition)
    readonly property bool isCategoryMode:
        CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.DDECategory
    readonly property int categoryHeaderHeight: 32
    readonly property int listRowHeight: Helper.windowed.listItemHeight

    function resetViewState() {
        scrollAnim.stop()
        listView.positionViewAtBeginning()
        listView.currentIndex = -1
    }
    function animateToContentY(targetY, knownMaxY) {
        // Section headers and the final short section can make the requested
        // position exceed the scrollable range; clamp so a jump never leaves
        // empty space above or below the list.
        const maxY = knownMaxY !== undefined
            ? knownMaxY
            : Math.max(0, listView.contentHeight - listView.height)
        const clamped = Math.max(0, Math.min(maxY, targetY))
        scrollAnim.stop()
        scrollAnim.from = listView.contentY
        scrollAnim.to = clamped
        scrollAnim.start()
    }
    function categoryContentHeight() {
        // Compute the section heights ourselves: ListView's contentHeight is
        // only an estimate while section delegates are still being created,
        // and can be too large until every section has been laid out.
        let total = 0
        for (let c = 0; c < AppsModel.categoryCount(); ++c) {
            const count = CategoryAppsProxyModel.categoryAppCount(c)
            if (count > 0)
                total += root.categoryHeaderHeight + count * root.listRowHeight
        }
        return total
    }
    function alphabetContentHeight() {
        let total = 0
        let prev = null
        const rows = CategorizedSortProxyModel.rowCount()
        for (let i = 0; i < rows; ++i) {
            const sec = String(CategorizedSortProxyModel.sectionLetterForRow(i)).toUpperCase()
            if (sec !== prev) {
                total += root.categoryHeaderHeight
                prev = sec
            }
            total += root.listRowHeight
        }
        return total
    }
    function scrollToLetter(character) {
        const target = String(character).toUpperCase()
        const rows = CategorizedSortProxyModel.rowCount()
        let total = 0
        let prev = null
        let targetY = -1
        for (let i = 0; i < rows; ++i) {
            const sec = String(CategorizedSortProxyModel.sectionLetterForRow(i)).toUpperCase()
            if (sec !== prev) {
                if (sec === target)
                    targetY = total
                total += root.categoryHeaderHeight
                prev = sec
            }
            total += root.listRowHeight
        }
        if (targetY < 0)
            return
        animateToContentY(targetY, Math.max(0, total - listView.height))
    }
    function scrollToCategory(categoryIndex) {
        if (!root.isCategoryMode)
            return
        // Compute the category's section-header offset from the fixed header
        // and row heights instead of forcing ListView to jump far away and
        // restoring its position, which left the sectioned list blank after
        // large scrolls.
        let targetY = 0
        for (let c = 0; c < categoryIndex; ++c) {
            const count = CategoryAppsProxyModel.categoryAppCount(c)
            if (count > 0)
                targetY += root.categoryHeaderHeight + count * root.listRowHeight
        }
        animateToContentY(targetY,
                          Math.max(0, root.categoryContentHeight() - listView.height))
    }

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: D.DTK.divider
    }

    ListView {
        id: listView
        anchors.fill: parent
        anchors.rightMargin: 6
        model: root.isCategoryMode ? CategoryAppsProxyModel : CategorizedSortProxyModel
        clip: true
        cacheBuffer: 800
        boundsBehavior: Flickable.StopAtBounds
        focus: true
        keyNavigationEnabled: true
        section.property: CategorizedSortProxyModel.sectionRoleName
        section.criteria: ViewSection.FullString
        section.delegate: Rectangle {
            readonly property bool isCategorySection: root.isCategoryMode
            readonly property string categoryIconName: isCategorySection
                ? AppsModel.categoryIcon(Number(section)) : ""
            width: listView.width
            height: root.categoryHeaderHeight
            color: "transparent"
            D.DciIcon {
                anchors {
                    left: parent.left
                    leftMargin: 12
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: 2
                }
                visible: isCategorySection && categoryIconName.length > 0
                sourceSize: Qt.size(18, 18)
                width: 18
                height: 18
                name: categoryIconName
            }
            Label {
                anchors {
                    left: parent.left
                    leftMargin: isCategorySection && categoryIconName.length > 0 ? 36 : 12
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: 2
                }
                text: {
                    if (CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.Alphabetary)
                        return String(section).toUpperCase()
                    return launcher.getCategoryName(section)
                }
                font.bold: true
                font.pixelSize: 13
                color: D.ColorSelector.textColor
                opacity: 0.7
            }
        }
        delegate: ItemDelegate {
            id: appDelegate
            width: listView.width
            height: root.listRowHeight
            rightPadding: 12
            leftPadding: 12
            highlighted: listView.currentIndex === index
            Drag.dragType: Drag.Automatic
            Drag.mimeData: Helper.generateDragMimeData(model.desktopId)

            contentItem: RowLayout {
                spacing: 10
                D.DciIcon {
                    id: appIcon
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 24
                    sourceSize: Qt.size(24, 24)
                    name: model.iconName || "application-x-desktop"
                }
                Label {
                    id: appLabel
                    Layout.fillWidth: true
                    text: model.display
                    color: D.ColorSelector.textColor
                    elide: Text.ElideRight
                    font.pixelSize: 14
                }
                D.DciIcon {
                    visible: model.autoStart
                    name: "emblem_autostart"
                    sourceSize: Qt.size(16, 16)
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                }
                Rectangle {
                    visible: (Plasmoid.configuration.showNewAppIndicator !== false)
                             && model.recentInstallation && model.lastLaunchedTime === 0
                    width: 8
                    height: 8
                    radius: 4
                    color: D.DTK.accent
                    border.width: 1
                    border.color: D.DTK.border
                }
            }
            background: WindowedItemBackground { button: appDelegate }
            AppToolTip {
                visible: appDelegate.hovered && !appDelegate.Drag.active && appLabel.text.length > 0
                title: model.display
                description: model.description || model.genericName || ""
            }
            onClicked: launcher.launchApp(model.desktopId)
            MouseArea {
                id: rightClickArea
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: {
                    const pt = rightClickArea.mapToItem(launcherWindow.contentItem, mouseX, mouseY)
                    launcher.showContextMenu(appDelegate, model, { anchorX: pt.x, anchorY: pt.y })
                }
            }
        }
        // Same wheel feel as Animated-plasma-task's Win11StartMenu: Kirigami's
        // event-filtering handler scrolls the Flickable with smooth animation
        // and touchpad inertia instead of the sticky hand-rolled glide.
        D.FastWheelHandler {
            target: listView
        }
    }

    D.Win11ScrollBar {
        id: appScrollBar
        flickable: listView
        anchors {
            top: listView.top
            bottom: listView.bottom
            right: parent.right
            topMargin: 4
            bottomMargin: 4
            rightMargin: 3
        }
    }

    D.ToolButton {
        id: alphaBtn
        anchors { right: parent.right; top: parent.top; topMargin: 4; rightMargin: 14 }
        width: 32
        height: 32
        z: 20
        visible: CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.Alphabetary
        icon.name: "character-set"
        icon.width: 20
        icon.height: 20
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: i18nc("@info:tooltip", "Jump to letter")
        onClicked: alphabetPopup.openAt(alphaBtn)
        background: WindowedItemBackground { button: alphaBtn }
    }

    D.ToolButton {
        id: categoryBtn
        anchors { right: parent.right; top: parent.top; topMargin: 4; rightMargin: 14 }
        width: 32
        height: 32
        z: 20
        visible: CategorizedSortProxyModel.categoryType === CategorizedSortProxyModel.DDECategory
        icon.name: "classify"
        icon.width: 20
        icon.height: 20
        ToolTip.visible: hovered
        ToolTip.delay: 500
        ToolTip.text: i18nc("@info:tooltip", "Jump to category")
        onClicked: categoryPopup.openAt(categoryBtn)
        background: WindowedItemBackground { button: categoryBtn }
    }

    CategoryJumpPopup {
        id: categoryPopup
        onCategoryClicked: index => root.scrollToCategory(index)
    }

    AlphabetCategoryPopup {
        id: alphabetPopup
        onCategoryClicked: character => root.scrollToLetter(character)
    }
    NumberAnimation {
        id: scrollAnim
        target: listView
        property: "contentY"
        duration: 360
        easing.type: Easing.OutCubic
        onFinished: {
            // A safety clamp against any late section-layout adjustment.
            const total = root.isCategoryMode
                ? root.categoryContentHeight()
                : root.alphabetContentHeight()
            const maxY = Math.max(0, total - listView.height)
            if (listView.contentY > maxY)
                listView.contentY = maxY
        }
    }
}
