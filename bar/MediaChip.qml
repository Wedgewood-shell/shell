import QtQuick
import Quickshell
import ".."

// The media pill in the bar. With media as the island's base state it lies exactly
// over the island and is the island's media view (the island itself draws none).
// When a higher base state (Helium's address bar) takes the island, it detaches and
// collapses to the left into a square chip beside it: the album art grows to fill
// it edge to edge while the title fades out. Its border is the track's progress,
// filling clockwise (dimmed while paused), expanded or collapsed.
//
// Lives in the island's coordinate space: x = 0 is the island's left edge.
Item {
    id: chip
    required property IslandState islandState
    property real dpr: 1
    // The island's current (animating) width, so the pill follows it exactly.
    property real islandWidth: Theme.islandMediaWidth
    // 0 = over the island, 1 = collapsed beside it.
    // 1 while the menu covers the island: the pill hides with the island when it
    // lies over it, and stays as a chip beside it.
    property real covered: 0
    // The open menu's left edge (Infinity without one): the chip moves left out of its way.
    property real menuLeft: Infinity
    property real collapse: islandState.mediaChip ? 1 : 0
    Behavior on collapse {
        NumberAnimation {
            duration: 420
            easing.type: Easing.InOutCubic
        }
    }
    // Shown as the island's media view, or as the chip; hidden while an alert or
    // the voice view has the island (they would be covered otherwise).
    // (Also while the expanded player is open, even with the media idle.)
    readonly property bool shown: (islandState.facts.media || (islandState.facts.mediaFocus && MediaService.player !== null))
        && (islandState.mediaChip || islandState.islandMode === "media")

    readonly property real chipSize: Theme.px(Theme.barHeight, dpr)
    // Width plus gap this chip takes beside the island (follows the collapse).
    readonly property real slot: shown ? (chipSize + Theme.chipGap) * collapse : 0
    readonly property real restX: -(chipSize + Theme.chipGap) * collapse
    x: restX + Math.min(0, menuLeft - Theme.chipGap - width - restX) * collapse
    width: islandWidth + (chipSize - islandWidth) * collapse
    height: chipSize
    property real shownFade: shown ? 1 : 0
    Behavior on shownFade {
        NumberAnimation {
            duration: Theme.fadeDuration
        }
    }
    opacity: shownFade * (1 - covered * (1 - collapse))
    visible: opacity > 0

    Rectangle {
        anchors.fill: parent
        radius: Theme.closedRadius
        color: Theme.surface
        clip: true
        MediaView {
            anchors.fill: parent
            active: true
            collapse: chip.collapse
        }
        Frame {}
        PerimeterProgress {
            anchors.fill: parent
            z: 101    // on the border, above the Frame
            radius: Theme.closedRadius
            value: MediaService.progress
            color: MediaService.playing ? Theme.highlight : Theme.alpha(Theme.highlight, 0.4)
        }
    }
}
