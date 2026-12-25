import QtQuick
import QtQuick.Window
Window {
    visible: true
    width: 100; height: 100
    Component.onCompleted: { console.log("hello from qml"); Qt.exit(7) }
}
