import QtQuick
import Quickshell
import ".."

// Square terminal button: a text glyph over a lowercase label; focus brackets the label.
Rectangle {
    id: btn
    property string glyph: ""
    property string label: ""
    property bool focused: false
    property bool spinning: false
    // On (e.g. scanning, discoverable): a tinted fill.
    property bool active: false
    property color tint: Theme.text
    readonly property bool lit: hover.containsMouse || focused
    signal clicked
    implicitWidth: 74
    implicitHeight: 74
    color: lit ? Theme.alpha(Theme.highlight, 0.14) : active ? Theme.alpha(Theme.highlight, 0.08) : Theme.alpha(Theme.raised, 0.6)
    border.width: 1
    border.color: focused ? Theme.alpha(Theme.highlight, 0.45) : lit ? Theme.border : Theme.borderSubtle
    // Focus: corner brackets, like the menu's own Frame.
    Frame {
        visible: btn.focused
        border.width: 0
        cornerColor: Theme.highlight
        cornerLength: 10
    }
    Behavior on color {
        ColorAnimation {
            duration: 100
        }
    }
    Column {
        anchors.centerIn: parent
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: btn.spinning ? Theme.spinnerFrames[spinTimer.frame % Theme.spinnerFrames.length] : btn.glyph
            color: btn.tint
            font.family: Theme.fontFamily
            font.pointSize: Theme.pt(18)
            Timer {
                id: spinTimer
                property int frame: 0
                interval: 120
                repeat: true
                running: btn.spinning
                onTriggered: frame++
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: btn.focused ? "[" + btn.label + "]" : btn.label
            color: btn.focused ? Theme.text : Theme.foreground
            font.family: Theme.fontFamily
            font.pointSize: Theme.pt(9)
            font.capitalization: Font.AllLowercase
        }
    }
    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        onClicked: btn.clicked()
    }
}
