import QtQuick
import Quickshell
import ".."

Pill {
    id: pill
    // Page-load progress traced around the island's perimeter.
    property bool showProgress: true
    // Draw the island's border (off when hosted inside a pill that has its own).
    property bool framed: true
    // Draw the media view (off in the bar, where bar/MediaChip.qml draws it on top so
    // that it can detach and collapse beside the island).
    property bool showMedia: true
    // Draw the media view's album art and title (off when the expanded player morphs them).
    property bool mediaHeroes: true
    accent: Theme.border
    color: Theme.surface
    clip: true
    // The border is a Frame above the views, so nothing a view draws can cover it.
    border.width: 0
    Frame {
        id: islandFrame
        visible: pill.framed
        border.color: pill.accent
    }
    // A new state (an alert, the address bar, media, a prompt) spins the brackets
    // clockwise; settling back to the clock spins them anticlockwise.
    Connections {
        target: IslandController
        function onIslandModeChanged() {
            if (pill.framed && pill.visible && pill.opacity > 0)
                islandFrame.sweep(IslandController.islandMode === "clock" ? -1 : 1)
        }
    }
    // Trace just the active side of the island. A dimmer glow shows the grace period.
    Canvas {
        id: edgeGlow
        anchors.fill: parent
        z: 102
        readonly property string edge: IslandController.hotEdge
        opacity: {
            switch (IslandController.hotEdgePhase) {
            case 1: return 1
            case 2: return 0.45
            case 3: return 0.30
            default: return 0
            }
        }
        Behavior on opacity { NumberAnimation { duration: 140 } }
        onEdgeChanged: if (edge !== "") requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.clearRect(0, 0, width, height)
            if (edge === "")
                return
            // Square island: light the whole active side.
            const w = width, h = height
            ctx.beginPath()
            if (edge === "left") {
                ctx.moveTo(1, 0)
                ctx.lineTo(1, h)
            } else if (edge === "right") {
                ctx.moveTo(w - 1, 0)
                ctx.lineTo(w - 1, h)
            } else if (edge === "top") {
                ctx.moveTo(0, 1)
                ctx.lineTo(w, 1)
            } else {
                ctx.moveTo(0, h - 1)
                ctx.lineTo(w, h - 1)
            }
            ctx.lineCap = "butt"
            ctx.strokeStyle = Theme.alpha(Theme.highlight, 0.30)
            ctx.lineWidth = 5
            ctx.stroke()
            ctx.strokeStyle = Theme.highlight
            ctx.lineWidth = 2
            ctx.stroke()
        }
    }
    // The hosting window's devicePixelRatio; geometry is snapped to whole pixels.
    property real dpr: 1
    implicitHeight: Theme.px(Theme.barHeight, dpr)
    implicitWidth: Theme.pxEven(baseWidth, dpr)
    readonly property real baseWidth: {
        if (alert.active)
            return alert.targetWidth + 36
        switch (IslandController.islandMode) {
        case "address":
        case "voice":
            return Theme.islandAddressWidth
        case "media":
            return Theme.islandMediaWidth
        case "gamepad":
            return Theme.islandPromptWidth
        default:
            return Theme.islandBaseWidth
        }
    }
    Behavior on implicitWidth {
        NumberAnimation {
            duration: 420
            easing.type: Easing.OutBack
            easing.overshoot: 1.1
        }
    }
    ClockView {
        id: clock
        anchors.fill: parent
    }
    AddressView {
        id: address
        anchors.fill: parent
    }
    VoiceView {
        id: voice
        anchors.fill: parent
    }
    RecordingView {
        id: recording
        anchors.fill: parent
    }
    GamepadView {
        id: gamepad
        anchors.fill: parent
    }
    MediaView {
        id: media
        anchors.fill: parent
        visible: pill.showMedia
        heroVisible: pill.mediaHeroes
    }
    PerimeterProgress {
        id: progressRing
        z: 101    // on the border, above the Frame
        // Follows load progress; on completion it runs to 1 and the ring then fades
        // out in place (it never rewinds). A new load restarts from its own value.
        property bool animate: true
        value: 0
        Behavior on value {
            enabled: progressRing.animate
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }
        Connections {
            target: Synergy
            function onProgressChanged() {
                if (Synergy.loading)
                    progressRing.value = Synergy.progress
            }
            function onLoadingChanged() {
                if (Synergy.loading) {
                    progressRing.animate = false
                    progressRing.value = Synergy.progress
                    progressRing.animate = true
                } else {
                    progressRing.value = 1
                }
            }
        }
        anchors.fill: parent
        radius: Theme.closedRadius
        visible: pill.showProgress && opacity > 0
        opacity: Synergy.active && Synergy.loading ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: 260
            }
        }
    }
    AlertView {
        id: alert
        anchors.centerIn: parent
    }
}
