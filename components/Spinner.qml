import QtQuick
import ".."

// Text spinner: a block quadrant stepping round (▖ ▘ ▝ ▗) while `running`.
Text {
    id: spin
    property bool running: true
    property int frame: 0
    // Unused (kept for call sites from the arc spinner).
    property real lineWidth: 0
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    color: Theme.text
    font.family: Theme.fontFamily
    font.pointSize: Theme.pt(18)
    text: Theme.spinnerFrames[frame % Theme.spinnerFrames.length]
    Timer {
        interval: 120
        repeat: true
        running: spin.running && spin.visible
        onTriggered: spin.frame++
    }
}
