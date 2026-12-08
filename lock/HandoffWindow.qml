import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// While unlocking: a copy of the island exactly where the bar draws it, on its own overlay
// surface. With niri's `skip-lock-transition` layer rule (namespace "island-handoff"), it
// stays put at full opacity while the desktop, the bar included, zooms back in, so the
// island the lock screen collapsed into never moves. ShellLock drops it once the bar shows
// its own island again.
PanelWindow {
    id: win
    required property var modelData
    screen: modelData

    // The bar's surface: flush with the top edge of the screen, the same height.
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.surfaceSize(Theme.topMargin + Theme.px(Theme.barHeight, devicePixelRatio), devicePixelRatio)
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "island-handoff"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Input goes to the bar beneath.
    mask: Region {}

    readonly property var place: LockController.placement(modelData.name)
    Item {
        x: win.place ? win.place.x : 0
        y: win.place ? win.place.y : 0
        visible: win.place !== null
        IslandGroup {
            screenName: win.modelData.name
            interactive: false
            c: win.place ? win.place.c : 0
            dpr: win.devicePixelRatio
        }
    }
}
