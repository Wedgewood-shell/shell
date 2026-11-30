import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import ".."

// The expanded media player: art, title and artist, a decorative equalizer, a
// seekable progress bar and transport controls. Opens in place over the island
// (or grows out of the collapsed media chip), on hover or with Copilot+M; with
// the keyboard, Space plays/pauses, Left/Right skip, Escape closes.
MenuPage {
    id: page
    showHeader: false
    inputReadOnly: true
    inPlace: true
    showResults: false
    contentWidth: Theme.islandMediaWidth
    contentHeight: 196
    readonly property var player: MediaService.player
    readonly property bool playing: MediaService.playing

    function handleKey(key) {
        if (!player)
            return false
        if (key === Qt.Key_Space || key === Qt.Key_MediaPlay || key === Qt.Key_MediaTogglePlayPause) {
            player.togglePlaying()
            return true
        }
        if (key === Qt.Key_Left && player.canGoPrevious) {
            player.previous()
            return true
        }
        if (key === Qt.Key_Right && player.canGoNext) {
            player.next()
            return true
        }
        return false
    }
    function submit() {
        if (player)
            player.togglePlaying()
    }

    // Anchor for the layout; the art itself is drawn on the overlay, growing out of
    // the island's album art (MediaView: 26 px at x 9, centred) as the pill opens.
    Item {
        id: art
        x: 18
        y: 18
        width: 76
        height: 76
    }
    AlbumArt {
        readonly property real t: page.overlay ? page.morph : 1
        readonly property real island: 26
        readonly property real islandH: page.overlay ? page.overlay.islandHeight : Theme.barHeight
        parent: page.overlay ? page.overlay : page
        // The page is centred in the pill; the island's view fills it.
        readonly property real dx: page.overlay ? (parent.width - page.width) / 2 : 0
        x: 9 + (art.x + dx - 9) * t
        y: (islandH - island) / 2 + (art.y - (islandH - island) / 2) * t
        width: island + (art.width - island) * t
        height: width
        radius: 6 + (Theme.closedRadius - 6) * t
        source: MediaService.artSource
        opacity: page.playing ? 1 : 0.6
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fadeDuration
            }
        }
    }
    Column {
        id: titles
        anchors.left: art.right
        anchors.leftMargin: 16
        anchors.right: eq.left
        anchors.rightMargin: 14
        anchors.verticalCenter: art.verticalCenter
        spacing: 3
        // Anchor for the layout; the title is drawn on the overlay (below).
        Item {
            id: titleSlot
            width: parent.width
            height: title.implicitHeight
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            visible: text !== ""
            text: MediaService.artist
            color: Theme.muted
            font.family: Theme.fontFamily
            font.pixelSize: 16
            font.weight: Font.DemiBold
        }
    }

    // The title morphs out of the island's (MediaView: 18 px, after the art, centred,
    // up to the elapsed/length text) into its place above the artist.
    TextMetrics {
        id: islandTime
        font.family: Theme.fontFamily
        font.features: Theme.tabularFigures
        font.pixelSize: 15
        font.weight: Font.DemiBold
        text: Theme.trackTime(MediaService.position) + " / " + Theme.trackTime(MediaService.length)
    }
    Text {
        id: title
        readonly property real t: page.overlay ? page.morph : 1
        readonly property real islandH: page.overlay ? page.overlay.islandHeight : Theme.barHeight
        readonly property real dx: page.overlay ? (parent.width - page.width) / 2 : 0
        readonly property real s0: 18 / 21
        readonly property real islandW: (parent.width - 45 - 18 - (MediaService.length > 0 ? islandTime.advanceWidth + 12 : 0)) / s0
        parent: page.overlay ? page.overlay : page
        transformOrigin: Item.TopLeft
        scale: s0 + (1 - s0) * t
        x: 45 + (titles.x + dx - 45) * t
        y: (islandH - implicitHeight * s0) / 2 + (titles.y - (islandH - implicitHeight * s0) / 2) * t
        width: islandW + (titles.width - islandW) * t
        elide: Text.ElideRight
        text: MediaService.title
        color: page.playing || t > 0.5 ? Theme.text : Theme.muted
        font.family: Theme.fontFamily
        font.pixelSize: 21
        font.weight: Font.DemiBold
    }

    // Decorative equalizer: bars bounce while playing and settle when paused.
    Row {
        id: eq
        anchors.right: parent.right
        anchors.rightMargin: 22
        anchors.verticalCenter: art.verticalCenter
        height: 28
        spacing: 3
        Repeater {
            model: 5
            Rectangle {
                id: barItem
                required property int index
                property real level: 0.2
                anchors.bottom: parent.bottom
                width: 4
                radius: 2
                height: Math.max(4, eq.height * level)
                color: index % 2 ? Theme.highlight : Theme.alpha(Theme.highlight, 0.7)
                Behavior on level {
                    NumberAnimation {
                        duration: 180
                        easing.type: Easing.OutQuad
                    }
                }
                Timer {
                    interval: 160 + barItem.index * 37
                    repeat: true
                    running: page.playing && page.visible
                    onTriggered: barItem.level = 0.25 + Math.random() * 0.75
                    onRunningChanged: if (!running) barItem.level = 0.15
                }
            }
        }
    }

    // Progress: elapsed, a seekable bar, remaining.
    Item {
        id: progressRow
        x: 18
        y: 114
        width: parent.width - 36
        height: 18
        readonly property real length: MediaService.length
        Text {
            id: elapsed
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            text: Theme.trackTime(seek.pressed ? seek.value * progressRow.length : MediaService.position)
            color: Theme.muted
            font.family: Theme.fontFamily
            font.features: Theme.tabularFigures
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        Text {
            id: remaining
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 44
            horizontalAlignment: Text.AlignRight
            text: progressRow.length > 0 ? "-" + Theme.trackTime(progressRow.length - (seek.pressed ? seek.value * progressRow.length : MediaService.position)) : ""
            color: Theme.muted
            font.family: Theme.fontFamily
            font.features: Theme.tabularFigures
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        Item {
            id: track
            anchors.left: elapsed.right
            anchors.right: remaining.left
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            height: 14
            readonly property real shown: seek.pressed ? seek.value : MediaService.progress
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: seek.containsMouse || seek.pressed ? 6 : 4
                radius: height / 2
                color: Theme.raised
                Rectangle {
                    width: parent.width * track.shown
                    height: parent.height
                    radius: parent.radius
                    color: page.playing ? Theme.text : Theme.muted
                }
            }
            MouseArea {
                id: seek
                anchors.fill: parent
                anchors.topMargin: -6
                anchors.bottomMargin: -6
                hoverEnabled: true
                enabled: page.player !== null && page.player.canSeek && progressRow.length > 0
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                property real value: 0
                function at(x) {
                    return Math.max(0, Math.min(1, x / width))
                }
                onPressed: mouse => value = at(mouse.x)
                onPositionChanged: mouse => {
                    if (pressed)
                        value = at(mouse.x)
                }
                onReleased: {
                    page.player.position = value * progressRow.length
                    MediaService.position = value * progressRow.length
                }
            }
        }
    }

    // Transport controls.
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 142
        height: 40
        spacing: 34
        component Control: Item {
            id: control
            property string glyph: ""
            property bool enabledAction: true
            property real size: 26
            signal triggered
            width: 44
            height: 40
            opacity: enabledAction ? 1 : 0.35
            Rectangle {
                anchors.centerIn: parent
                width: 40
                height: 36
                radius: 10
                color: Theme.raised
                opacity: area.containsMouse && control.enabledAction ? 1 : 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                    }
                }
            }
            IconLabel {
                anchors.centerIn: parent
                text: control.glyph
                color: Theme.text
                font.pixelSize: control.size
                font.weight: Font.Normal
                scale: area.pressed ? 0.88 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: 90
                    }
                }
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                enabled: control.enabledAction
                cursorShape: Qt.PointingHandCursor
                onClicked: control.triggered()
            }
        }
        Control {
            glyph: Theme.cp(0xF045F)    // rewind
            enabledAction: page.player !== null && page.player.canGoPrevious
            onTriggered: page.player.previous()
        }
        Control {
            glyph: page.playing ? Theme.cp(0xF03E4) : Theme.cp(0xF040A)    // pause / play
            size: 32
            enabledAction: page.player !== null && page.player.canTogglePlaying
            onTriggered: page.player.togglePlaying()
        }
        Control {
            glyph: Theme.cp(0xF0211)    // fast-forward
            enabledAction: page.player !== null && page.player.canGoNext
            onTriggered: page.player.next()
        }
    }
}
