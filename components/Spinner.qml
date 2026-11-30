import QtQuick
import ".."

// Circular spinner: a three-quarter arc turning while `running`.
Canvas {
    id: spin
    property bool running: true
    property color color: Theme.text
    property real lineWidth: 2.5
    implicitWidth: 18
    implicitHeight: 18
    onColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.clearRect(0, 0, width, height)
        ctx.strokeStyle = color
        ctx.lineWidth = lineWidth
        ctx.lineCap = "round"
        ctx.beginPath()
        ctx.arc(width / 2, height / 2, Math.min(width, height) / 2 - lineWidth, 0, Math.PI * 1.5)
        ctx.stroke()
    }
    RotationAnimator on rotation {
        running: spin.running && spin.visible
        from: 0
        to: 360
        duration: 900
        loops: Animation.Infinite
    }
}
