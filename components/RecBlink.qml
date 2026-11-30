import QtQuick
import ".."

// Pulsing red recording dot.
Rectangle {
    id: dot
    property bool running: true
    width: 9
    height: 9
    radius: 5
    color: Theme.danger
    SequentialAnimation on opacity {
        running: dot.running
        loops: Animation.Infinite
        NumberAnimation {
            to: 0.25
            duration: 700
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            to: 1.0
            duration: 700
            easing.type: Easing.InOutSine
        }
    }
}
