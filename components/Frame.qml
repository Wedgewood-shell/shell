import QtQuick
import ".."

// A pill's border, drawn above its content instead of by the pill itself. Whatever
// a view draws inside (edge fades, marquee masks, backgrounds) then can never cover
// or fade the border. Put it inside the pill and give the pill border.width: 0.
// Terminal box: a thin square rule with brighter corner brackets (┌ ┐ └ ┘).
//
// sweep(dir) moves each bracket half a lap round the border like an inchworm
// (clockwise for dir 1, anticlockwise for -1): its leading end sets off first, so the
// bracket stretches; then it travels at full length; once the leading end reaches its
// new corner it stops there and the trailing end catches up, shrinking the bracket
// back onto that corner. The brackets are segments of the perimeter (`cornerLength`
// each way of a corner at rest), drawn as one rectangle per edge they cover, so they
// stay crisp and follow resizes.
Rectangle {
    id: frame
    anchors.fill: parent
    // Above any content; overlays that belong on the border itself (the island's
    // page-load ring) go higher.
    z: 100
    color: "transparent"
    radius: parent && parent.radius !== undefined ? parent.radius : 0
    border.width: 1
    border.color: Theme.border
    property bool corners: true
    property color cornerColor: Theme.alpha(Theme.highlight, 0.9)
    property real cornerLength: 7
    property real cornerWidth: 2
    // Full length of a travelling bracket, as a share of the distance it travels.
    property real sweepReach: 0.3
    property int sweepDuration: Theme.morphDuration + 350
    // Corners travelled per sweep (2 = half a lap).
    property int sweepCorners: 2
    property int direction: 1

    // 0..1 through a sweep; 0 (and 1) is the resting brackets.
    property real phase: 0
    function sweep(dir) {
        if (!corners)
            return
        const d = dir === -1 ? -1 : 1
        // A reversal restarts the spin the other way.
        if (sweepAnimation.running && d !== direction)
            sweepAnimation.stop()
        direction = d
        // A sweep already under way keeps going from where it is.
        if (sweepAnimation.running)
            return
        phase = 0
        sweepAnimation.start()
    }
    NumberAnimation {
        id: sweepAnimation
        target: frame
        property: "phase"
        from: 0
        to: 1
        duration: frame.sweepDuration
        onFinished: frame.phase = 0
    }

    readonly property real w: width
    readonly property real h: height
    readonly property real perimeter: 2 * (w + h)
    // Corners along the perimeter, clockwise from the top-left.
    readonly property var cornerAt: [0, w, w + h, 2 * w + h, perimeter]
    // Perimeter position `f` corners round from the top-left, unwrapped (so laps
    // add up, either way round).
    function along(f) {
        const k = Math.floor(f), i = ((k % 4) + 4) % 4
        return Math.floor(k / 4) * perimeter + cornerAt[i] + (cornerAt[i + 1] - cornerAt[i]) * (f - k)
    }
    // Eased progress; the trailing end lags the leading one by `lag` of it. Each end
    // moves at a steady pace inside the eased window, so the middle of the trip keeps
    // the full length.
    readonly property real progress: phase < 0.5 ? 2 * phase * phase : 1 - Math.pow(-2 * phase + 2, 2) / 2
    readonly property real lag: sweepReach / (1 + sweepReach)
    readonly property real lead: Math.min(1, progress / (1 - lag))
    readonly property real trail: Math.max(0, (progress - lag) / (1 - lag))

    // Overlap of bracket `i` with the edge running from perimeter position e0 to e1.
    function overlap(i, e0, e1) {
        const d = direction, start = along(i), travel = along(i + d * sweepCorners) - start
        const front = start + d * cornerLength + travel * lead
        const back = start - d * cornerLength + travel * trail
        let lo = Math.min(front, back), hi = Math.max(front, back)
        const shift = Math.floor(lo / perimeter) * perimeter
        lo -= shift
        hi -= shift
        // [lo, hi) may run past the end of the lap; the rest wraps to its start.
        let best = [0, 0]
        for (const lap of [0, -perimeter]) {
            const a = Math.max(e0, lo + lap), b = Math.min(e1, hi + lap)
            if (b - a > best[1] - best[0])
                best = [a, b]
        }
        return best
    }

    Repeater {
        // 4 segments x 4 edges.
        model: frame.corners ? 16 : 0
        Rectangle {
            required property int index
            readonly property int seg: index % 4
            readonly property int edge: Math.floor(index / 4)
            readonly property real e0: frame.cornerAt[edge]
            readonly property real e1: frame.cornerAt[edge + 1]
            readonly property var span: frame.overlap(seg, e0, e1)
            readonly property real len: span[1] - span[0]
            readonly property real from: span[0] - e0
            visible: len > 0.01
            color: frame.cornerColor
            // top: left to right; right: top to bottom; bottom: right to left; left: bottom to top
            x: edge === 0 ? from : edge === 1 ? frame.w - frame.cornerWidth : edge === 2 ? frame.w - from - len : 0
            y: edge === 0 ? 0 : edge === 1 ? from : edge === 2 ? frame.h - frame.cornerWidth : frame.h - from - len
            width: edge === 0 || edge === 2 ? len : frame.cornerWidth
            height: edge === 0 || edge === 2 ? frame.cornerWidth : len
        }
    }
}
