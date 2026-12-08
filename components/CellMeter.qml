import QtQuick
import ".."

// A character meter, "█████░░░░░": as many cells as fit `width`, `frac` of them solid.
// Steps cell by cell, like a terminal progress bar.
Text {
    id: meter
    property real frac: 0
    property color fill: Theme.highlight
    property color track: Theme.border
    property real size: 9
    readonly property int cells: Math.max(1, Math.floor(width / Theme.cell(size)))
    readonly property int filled: Math.max(0, Math.min(cells, Math.round(frac * cells)))
    textFormat: Text.StyledText
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.fontFamily
    font.pointSize: Theme.pt(size)
    text: "<font color='" + fill + "'>" + "█".repeat(filled) + "</font><font color='" + track + "'>" + "░".repeat(cells - filled) + "</font>"
}
