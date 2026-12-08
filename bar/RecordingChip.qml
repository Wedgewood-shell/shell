import QtQuick
import Quickshell
import ".."

// Collapsed screen-recording indicator beside the island (blinker + elapsed time),
// shown while a higher base state (address bar, or music after the first 5 s) has
// the island. Lives in the island's coordinate space: x = 0 is the island's left edge.
Item {
    id: chip
    property real dpr: 1
    property real islandWidth: Theme.islandBaseWidth
    readonly property bool shown: IslandController.recordingChip
    // Width plus gap this chip takes beside the island (0 while hidden).
    property real slot: shown ? width + Theme.chipGap : 0
    Behavior on slot {
        NumberAnimation {
            duration: 420
            easing.type: Easing.InOutCubic
        }
    }
    readonly property real chipSize: Theme.px(Theme.barHeight, dpr)
    // The open menu's right edge (-Infinity without one): the chip moves right out of its way.
    property real menuRight: -Infinity
    x: Math.max(islandWidth, menuRight) + Theme.chipGap
    width: Math.max(chipSize, row.implicitWidth + 2 * 14)
    height: chipSize
    opacity: shown ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.fadeDuration
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.closedRadius
        color: Theme.surface
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            RecBlink {
                anchors.verticalCenter: parent.verticalCenter
                running: chip.shown
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.clockTime(CaptureService.recSecs)
                color: Theme.danger
                font.family: Theme.fontFamily
                font.features: Theme.tabularFigures
                font.pointSize: Theme.pt(16)
                font.weight: Font.DemiBold
            }
        }
        Frame {}
    }
}
