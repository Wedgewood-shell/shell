import QtQuick
import ".."

// Blinking red recording block, on and off like a terminal cursor.
Rectangle {
    id: dot
    property bool running: true
    width: 9
    height: 9
    color: Theme.danger
    SequentialAnimation on opacity {
        running: dot.running
        loops: Animation.Infinite
        PropertyAction { value: 1 }
        PauseAnimation { duration: 600 }
        PropertyAction { value: 0.15 }
        PauseAnimation { duration: 400 }
    }
}
