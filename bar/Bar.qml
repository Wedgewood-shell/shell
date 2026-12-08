import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property alias islandState: islandGroup.islandState

    // Compact while an expanded full-width window reaches under the bar: the floating
    // pills become a flush, full-width strip with a background, and modules shrink.
    // Smart fullscreen (a window up to the very top) uses a fading tint instead.
    // Follows niri's camera; see BarMode.
    BarModeFollower {
        id: mode
        output: bar.modelData.name
        outputWidth: bar.modelData.width
        outputHeight: bar.modelData.height
    }
    readonly property real c: mode.c
    readonly property real moduleScale: 1 - (1 - Theme.compactScale) * c
    readonly property real stripY: Theme.topMargin * (1 - c)
    readonly property real stripH: Theme.barHeight + (Theme.compactBarHeight - Theme.barHeight) * c
    readonly property real sidePad: 16 + (Theme.compactPadding - 16) * c
    readonly property bool fullscreen: FullscreenBar.coversBar(modelData.name, modelData.width, modelData.height)
    readonly property bool launcherHere: OverlayController.launcherMapped && OverlayController.launcherScreen === modelData.name
    property bool edgeRevealed: false
    // Let exclusive fullscreen windows keep pointer input at the top edge.
    readonly property bool edgeRevealBlocked: fullscreen && FullscreenBar.activeWindow(modelData.name)?.is_exclusive === true
    readonly property bool shown: !fullscreen || edgeRevealed
    property real revealProgress: edgeRevealed ? 1 : 0
    Behavior on revealProgress {
        NumberAnimation {
            duration: 200
            easing.type: bar.edgeRevealed ? Easing.OutCubic : Easing.InCubic
        }
    }
    readonly property real slideOffset: fullscreen ? -height * (1 - revealProgress) : 0
    onFullscreenChanged: if (!fullscreen) edgeRevealed = false
    onEdgeRevealBlockedChanged: if (edgeRevealBlocked) edgeRevealed = false
    Component.onCompleted: FullscreenBar.setBar(modelData.name, bar)
    Component.onDestruction: if (modelData) FullscreenBar.setBar(modelData.name, null)

    // The surface is flush with the screen edges; the resting margins are drawn inside it.
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.surfaceSize(Theme.topMargin + Theme.px(Theme.barHeight, devicePixelRatio), devicePixelRatio)
    // Constant, so ordinary windows never resize; expanded windows reach under the bar
    // through niri's full-width-to-edges-top instead (see Theme.barZone).
    exclusiveZone: Theme.barZone
    color: "transparent"
    WlrLayershell.namespace: "island-bar"
    WlrLayershell.layer: fullscreen ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {
        item: bar.edgeRevealBlocked || (bar.fullscreen && bar.launcherHere) ? null : hitArea
    }
    Item {
        id: hitArea
        y: bar.fullscreen ? 0 : bar.stripY
        width: parent.width
        // Keep the rest of the fullscreen app interactive when the bar is hidden.
        height: bar.fullscreen ? (bar.edgeRevealed ? bar.height : 2) : bar.stripH
        HoverHandler {
            id: edgeHover
            enabled: bar.fullscreen && !bar.edgeRevealBlocked && !bar.launcherHere
            blocking: false
            onHoveredChanged: if (hovered) bar.edgeRevealed = true
        }
    }
    Timer {
        interval: 420
        running: bar.edgeRevealed && !edgeHover.hovered && !bar.launcherHere
        onTriggered: bar.edgeRevealed = false
    }

    Rectangle {
        id: background
        width: parent.width
        height: bar.stripY + bar.stripH
        y: bar.slideOffset
        color: Theme.compactBackground
        opacity: mode.plain
        visible: opacity > 0
    }
    // Smart fullscreen: the tint fades from the top edge to nothing, running a little
    // past the strip (to the surface bottom) so there is no hard edge over the window.
    Rectangle {
        width: parent.width
        height: parent.height
        y: bar.slideOffset
        opacity: mode.smart
        visible: opacity > 0
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Theme.compactBackground
            }
            GradientStop {
                position: bar.stripH / Math.max(1, bar.height) * 0.5
                color: Theme.alpha(Theme.background, Theme.kittyOpacity * 0.7)
            }
            GradientStop {
                position: 1
                color: Theme.alpha(Theme.background, 0)
            }
        }
    }

    Item {
        id: content
        enabled: bar.shown && !(bar.fullscreen && bar.launcherHere)
        x: bar.sidePad
        y: bar.stripY + bar.slideOffset
        width: parent.width - 2 * bar.sidePad
        height: bar.stripH

        // Left: focused window / switcher lives in WindowSwitcher (its own surface).

        // ---- center: dynamic island (+ media chip left of it, recording chip right) ----
        // The island and the chip scale together for the compact bar, about the
        // island's centre (the island stays centred; the chip hangs off its right).
        IslandGroup {
            id: islandGroup
            screenName: bar.modelData.name
            dpr: bar.devicePixelRatio
            c: bar.c
            anchors.horizontalCenter: parent.horizontalCenter
            // Centring rounds to whole logical pixels by default, which at a fractional
            // scale lands the edges on half device pixels; the width is snapped instead.
            anchors.alignWhenCentered: false
            anchors.horizontalCenterOffset: islandGroup.centerOffset
            // The lock screen's copy stands in for it while locked (see LockController).
            opacity: LockController.barIslandHidden ? 0 : 1
            Component.onCompleted: LockController.registerIsland(bar.modelData.name, islandGroup)
            Component.onDestruction: LockController.registerIsland(bar.modelData.name, null)
        }

        // ---- right: tray + status ----
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            scale: bar.moduleScale
            transformOrigin: Item.Right
            spacing: 0

            // System tray: 8 + 13 (status pill's left padding) = the 21px icon spacing.
            Item {
                visible: trayRow.implicitWidth > 0
                width: 13 + trayRow.implicitWidth + 8
                height: Theme.barHeight
                Tray {
                    id: trayRow
                    x: 13
                    anchors.verticalCenter: parent.verticalCenter
                    window: bar
                }
            }

            StatusPill {}

            // Date/time, shown here while a non-clock base state owns the island.
            Item {
                id: clockSlot
                readonly property bool shown: bar.islandState.clockInBar
                property real p: shown ? 1 : 0
                Behavior on p {
                    NumberAnimation {
                        duration: 380
                        easing.type: Easing.OutCubic
                    }
                }
                visible: p > 0
                height: Theme.barHeight
                // 13 (status pill's right padding) + 8 = the 21px icon spacing; 13 keeps the right margin
                width: (barClock.implicitWidth + 13 + 8) * p
                clip: true
                Pill {
                    anchors.right: parent.right
                    width: barClock.implicitWidth + 13
                    height: parent.height
                    color: "transparent"
                    border.width: 0
                    opacity: clockSlot.p
                    Text {
                        id: barClock
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: SystemService.clockText
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.features: Theme.tabularFigures
                        font.pointSize: Theme.pt(Theme.barFontSize)
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
