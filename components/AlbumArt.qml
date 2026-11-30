import QtQuick
import Quickshell.Widgets
import ".."

// Rounded album art, or a music note while there is none (or it hasn't loaded).
ClippingRectangle {
    id: art
    property string source: ""
    radius: 6
    color: Theme.raised

    Image {
        id: image
        anchors.fill: parent
        source: art.source
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        // Players (Chromium) reuse temporary file paths for different covers.
        cache: false
        smooth: true
        mipmap: true
        // Decoded at a fixed size: tying it to the (animated) width reloaded the
        // image on every frame of a resize and flashed the placeholder note.
        sourceSize.width: 128
        sourceSize.height: 128
        visible: status === Image.Ready
    }
    IconLabel {
        anchors.centerIn: parent
        visible: image.status !== Image.Ready
        text: Theme.cp(0xF075A)    // music note
        color: Theme.muted
        font.pixelSize: Math.round(art.height * 0.55)
        font.weight: Font.Normal
    }
}
