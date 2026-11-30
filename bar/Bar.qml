import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: bar
    required property var modelData
    screen: modelData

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
        item: bar.fullscreen && bar.launcherHere ? null : hitArea
    }
    Item {
        id: hitArea
        y: bar.fullscreen ? 0 : bar.stripY
        width: parent.width
        // Keep the rest of the fullscreen app interactive when the bar is hidden.
        height: bar.fullscreen ? (bar.edgeRevealed ? bar.height : 2) : bar.stripH
        HoverHandler {
            id: edgeHover
            enabled: bar.fullscreen && !bar.launcherHere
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
        Item {
            id: islandGroup
            anchors.horizontalCenter: parent.horizontalCenter
            // Centring rounds to whole logical pixels by default, which at a fractional
            // scale lands the edges on half device pixels; the width is snapped instead.
            anchors.alignWhenCentered: false
            // The island and its chips are centred together: the island moves left by
            // half of what the chips take, snapped to whole device pixels.
            readonly property real centerOffset: Math.round((mediaChip.slot - recChip.slot) / 2 * island.dpr) / island.dpr
            anchors.horizontalCenterOffset: centerOffset
            // The menu grows from (and collapses back to) the island where it is.
            onCenterOffsetChanged: OverlayController.setIslandOffset(bar.modelData.name, centerOffset)
            Component.onCompleted: OverlayController.setIslandOffset(bar.modelData.name, centerOffset)
            width: island.width
            height: island.height
            // Top-aligned (not centred) so every edge stays on a whole device pixel,
            // also when compact (see Theme.compactLength).
            y: Theme.compactTopFor(height, island.dpr) * bar.c
            transform: Scale {
                id: groupScale
                origin.x: islandGroup.width / 2
                xScale: 1 + (Theme.compactLengthEven(island.width, island.dpr) / Math.max(1, island.width) - 1) * bar.c
                yScale: 1 + (Theme.compactLength(island.height, island.dpr) / Math.max(1, island.height) - 1) * bar.c
            }
            // The open menu covers the island (it morphs out of it), so the island
            // hides under it; chips beside it stay (see MediaChip.covered).
            // (Not when the media player grows out of the media chip instead.)
            readonly property bool menuHereBusy: OverlayController.launcherBusy && OverlayController.launcherScreen === bar.modelData.name
            readonly property bool fromChip: OverlayController.launcherMode === "media" && OverlayController.launcherOrigin !== null
            property real covered: menuHereBusy && !fromChip ? 1 : 0
            Behavior on covered {
                NumberAnimation {
                    duration: Theme.islandFadeDuration
                }
            }
            // The menu's edges in this item's coordinates (x = 0 is the island's left
            // edge), so the chips beside the island stay clear of the open menu.
            readonly property bool menuHere: OverlayController.launcherScreen === bar.modelData.name && OverlayController.menuRight > OverlayController.menuLeft
            // (Unscaled: on a compact bar this item scales about its centre.)
            function local(x) {
                return (x - centerOffset) / groupScale.xScale + width / 2
            }
            readonly property real menuLeft: menuHere ? local(OverlayController.menuLeft) : Infinity
            readonly property real menuRight: menuHere ? local(OverlayController.menuRight) : -Infinity

            Island {
                id: island
                dpr: bar.devicePixelRatio
                showMedia: false    // the media pill below draws it
                opacity: 1 - islandGroup.covered
                // Hovering the media island expands it into the player.
                HoverHandler {
                    id: islandHover
                    enabled: IslandController.islandMode === "media"
                }
                onImplicitWidthChanged: OverlayController.setIslandWidth(bar.modelData.name, implicitWidth)
                Component.onCompleted: OverlayController.setIslandWidth(bar.modelData.name, implicitWidth)
            }
            // Media: over the island as its media view, or detached and collapsed
            // into a chip beside it while the address bar has the island.
            RecordingChip {
                id: recChip
                dpr: island.dpr
                islandWidth: island.width
                menuRight: islandGroup.menuRight
            }
            MediaChip {
                id: mediaChip
                dpr: island.dpr
                islandWidth: island.width
                covered: islandGroup.covered
                // The player grows out of the chip itself: the chip hides under it
                // rather than moving out of its way.
                hidden: islandGroup.menuHereBusy && islandGroup.fromChip
                menuLeft: OverlayController.launcherMode === "media" ? Infinity : islandGroup.menuLeft
                HoverHandler {
                    id: chipHover
                    enabled: IslandController.mediaChip
                }
                // Where the collapsed chip is drawn (relative to the output's centre),
                // so the player can grow out of it.
                readonly property var geom: collapse === 1 && IslandController.mediaChip ? ({
                        offset: islandGroup.centerOffset + (x + width / 2 - islandGroup.width / 2) * groupScale.xScale,
                        width: width
                    }) : null
                onGeomChanged: OverlayController.setMediaChip(bar.modelData.name, geom)
            }
            Timer {
                interval: 350
                running: (islandHover.hovered || chipHover.hovered) && !OverlayController.launcherOpen
                onTriggered: OverlayController.openMedia(bar.modelData.name, true)
            }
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
                readonly property bool shown: IslandController.clockInBar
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
                        font.pixelSize: Theme.barFontSize
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
