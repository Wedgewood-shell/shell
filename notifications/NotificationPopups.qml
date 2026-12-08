import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

// Notification popups: a stack in the top-right corner, below the bar, newest on top,
// on the output with the focused workspace. One window (not one per screen), so each
// notification has exactly one card and one timer.
PanelWindow {
    id: win
    readonly property string focusedOutput: {
        const ws = NiriService.workspaces[NiriService.focusedWs]
        return ws ? ws.output : ""
    }
    screen: Quickshell.screens.find(s => s.name === focusedOutput) ?? Quickshell.screens[0]
    visible: NotificationService.popups.count > 0
    color: "transparent"
    anchors {
        top: true
        right: true
    }
    // Below the bar's exclusive zone; the right edge lines up with the bar's modules.
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    readonly property int sideMargin: 16
    implicitWidth: Theme.surfaceSize(380 + sideMargin, devicePixelRatio)
    implicitHeight: Theme.surfaceSize(Math.min(screen ? screen.height - Theme.barZone : 800, 900), devicePixelRatio)
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "island-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Only the cards take the pointer.
    mask: Region {
        item: stack
    }

    Column {
        id: stack
        x: 0
        y: 0
        spacing: 8
        // The others glide into place when a card arrives or leaves.
        move: Transition {
            NumberAnimation {
                properties: "y"
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
        Repeater {
            model: NotificationService.popups
            NotificationCard {
                dpr: win.devicePixelRatio
            }
        }
    }
}
