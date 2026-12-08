import QtQuick
import Quickshell
import ".."

// The dynamic island with the chips beside it, as the bar shows it. The lock screen draws
// an identical, non-interactive copy (`interactive: false`) exactly where the bar's is, and
// morphs it into its dialog.
Item {
    id: group
    required property string screenName
    property real dpr: 1
    // Compact bar factor (see BarModeFollower).
    property real c: 0
    // The bar's own island: hover to open the player, hide under menus, report geometry.
    property bool interactive: true
    // Expose the island itself (e.g. for its clock).
    readonly property alias island: island
    readonly property alias islandState: presentation
    IslandState {
        id: presentation
        output: group.screenName
    }
    // The island as drawn (after the compact scale), relative to this item's x and parent.
    readonly property real visualWidth: island.width * groupScale.xScale
    readonly property real visualHeight: island.height * groupScale.yScale
    readonly property real visualLeft: width / 2 - visualWidth / 2
    readonly property real visualTop: y
    readonly property real visualRadius: Theme.closedRadius * groupScale.yScale
    // The island and its chips are centred together: the island moves left by
    // half of what the chips take, snapped to whole device pixels.
    readonly property real centerOffset: Math.round((mediaChip.slot - recChip.slot) / 2 * island.dpr) / island.dpr
    // The menu grows from (and collapses back to) the island where it is.
    onCenterOffsetChanged: if (interactive) OverlayController.setIslandOffset(group.screenName, centerOffset)
    Component.onCompleted: if (interactive) OverlayController.setIslandOffset(group.screenName, centerOffset)
    width: island.width
    height: island.height
    // At the top of the floating strip; in compact mode keep its bottom edge flush.
    y: Theme.compactTopFor(height, island.dpr) * group.c
    transform: Scale {
        id: groupScale
        origin.x: group.width / 2
        xScale: 1 + (Theme.compactLengthEven(island.width, island.dpr) / Math.max(1, island.width) - 1) * group.c
        yScale: 1 + (Theme.compactLength(island.height, island.dpr) / Math.max(1, island.height) - 1) * group.c
    }
    // The open menu covers the island (it morphs out of it), so the island
    // hides under it; chips beside it stay (see MediaChip.covered).
    property real covered: interactive && OverlayController.launcherBusy && OverlayController.launcherScreen === group.screenName ? 1 : 0
    Behavior on covered {
        NumberAnimation {
            duration: Theme.islandFadeDuration
        }
    }
    // The menu's edges in this item's coordinates (x = 0 is the island's left
    // edge), so the chips beside the island stay clear of the open menu.
    readonly property bool menuHere: interactive && OverlayController.launcherScreen === group.screenName && OverlayController.menuRight > OverlayController.menuLeft
    // (Unscaled: on a compact bar this item scales about its centre.)
    function local(x) {
        return (x - centerOffset) / groupScale.xScale + width / 2
    }
    readonly property real menuLeft: menuHere ? local(OverlayController.menuLeft) : Infinity
    readonly property real menuRight: menuHere ? local(OverlayController.menuRight) : -Infinity

    Island {
        id: island
        islandState: presentation
        dpr: group.dpr
        showMedia: false    // the media pill below draws it
        opacity: 1 - group.covered
        // Hovering the media island expands it into the player.
        HoverHandler {
            id: islandHover
            enabled: group.interactive && presentation.islandMode === "media"
        }
        onImplicitWidthChanged: if (group.interactive) OverlayController.setIslandWidth(group.screenName, implicitWidth)
        Component.onCompleted: if (group.interactive) OverlayController.setIslandWidth(group.screenName, implicitWidth)
    }
    // Media: over the island as its media view, or detached and collapsed
    // into a chip beside it while the address bar has the island.
    RecordingChip {
        id: recChip
        dpr: island.dpr
        islandWidth: island.width
        shown: presentation.recordingChip
        menuRight: group.menuRight
    }
    MediaChip {
        id: mediaChip
        islandState: presentation
        dpr: island.dpr
        islandWidth: island.width
        covered: group.covered
        HoverHandler {
            id: chipHover
            enabled: group.interactive && presentation.mediaChip
        }
    }
    Timer {
        interval: 350
        running: group.interactive && (islandHover.hovered || chipHover.hovered) && !OverlayController.launcherOpen
        onTriggered: OverlayController.openMedia(group.screenName, true)
    }
}
