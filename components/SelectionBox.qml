import QtQuick
import ".."

// The selection cursor for lists and tiles: a tinted box with a faint accent rule and
// bright corner brackets, the same frame the menus use. Its edges are snapped to device
// pixels on their own, since list highlights glide between rows that may sit on half
// pixels (46 px rows at 1.25 scale), where a 1 px rule would smear.
Rectangle {
    id: box
    property bool shown: true
    property color accent: Theme.highlight
    readonly property real dpr: Window.window ? Window.window.devicePixelRatio : 1
    color: shown ? Theme.alpha(accent, 0.12) : "transparent"
    Frame {
        visible: box.shown
        anchors.fill: undefined
        x: Theme.px(box.x, box.dpr) - box.x + 1
        y: Theme.px(box.y, box.dpr) - box.y + 1
        width: Theme.px(box.width, box.dpr) - 2
        height: Theme.px(box.height, box.dpr) - 2
        border.color: Theme.alpha(box.accent, 0.35)
        cornerColor: box.accent
        cornerLength: 8
    }
}
