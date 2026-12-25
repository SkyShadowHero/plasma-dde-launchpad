import QtQuick
import org.kde.plasma.private.kicker as Kicker

Item {
    id: root
    Kicker.RootModel {
        id: rm
        autoPopulate: false
        flat: true
        sorted: false
        showSeparators: false
        showTopLevelItems: true
        showAllApps: true
        showAllAppsCategorized: false
        showRecentApps: false
        showRecentDocs: false
        showRecentFolders: false
        showPowerSession: false
        showFavoritesPlaceholder: true
        highlightNewlyInstalledApps: false
        Component.onCompleted: {
            console.log("created rows", rm.rowCount())
            rm.refresh()
        }
    }
    Connections {
        target: rm
        function onRefreshed() {
            console.log("refreshed rows", rm.rowCount())
            for (let row = 0; row < rm.rowCount(); ++row) {
                const child = rm.modelForRow(row)
                console.log("ROW", row, "label=", rm.labelForRow(row), "count=", child ? child.count : -1,
                            "icon=", rm.data(rm.index(row, 0), Qt.DecorationRole))
                if (row >= 2 && child && child.count > 0) {
                    const first = child.index(0, 0)
                    const roles = child.roleNames ? child.roleNames() : []
                    console.log("  roles:", JSON.stringify(roles))
                    for (const r of roles) {
                        const v = child.data(first, r)
                        console.log("  ", r, "=", String(v).substring(0, 80))
                    }
                }
            }
            Qt.quit()
        }
    }
    Timer {
        interval: 8000
        running: true
        onTriggered: { console.log("timeout"); Qt.quit() }
    }
}
