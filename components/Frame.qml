import QtQuick
import ".."

// A pill's border, drawn above its content instead of by the pill itself. Whatever
// a view draws inside (edge fades, marquee masks, backgrounds) then can never cover
// or fade the border. Put it inside the pill and give the pill border.width: 0.
// Terminal box: a thin square rule with brighter corner brackets (┌ ┐ └ ┘).
Rectangle {
    id: frame
    anchors.fill: parent
    // Above any content; overlays that belong on the border itself (the island's
    // page-load ring) go higher.
    z: 100
    color: "transparent"
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    border.width: 1
    border.color: Theme.border
    property bool corners: true
    property color cornerColor: Theme.alpha(Theme.highlight, 0.9)
    property real cornerLength: 7
    property real cornerWidth: 2
    Repeater {
        model: frame.corners ? 4 : 0
        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index >= 2
            x: atRight ? frame.width - width : 0
            y: atBottom ? frame.height - height : 0
            width: Math.min(frame.cornerLength, frame.width / 2)
            height: Math.min(frame.cornerLength, frame.height / 2)
            Rectangle {
                y: parent.atBottom ? parent.height - height : 0
                width: parent.width
                height: frame.cornerWidth
                color: frame.cornerColor
            }
            Rectangle {
                x: parent.atRight ? parent.width - width : 0
                width: frame.cornerWidth
                height: parent.height
                color: frame.cornerColor
            }
        }
    }
}
