import QtQuick
import Quickshell
import Quickshell.Widgets
import ".."

// One notification: app line with a close button, summary, body, an optional image,
// progress hint and action buttons. Pops in with the corner brackets travelling round
// clockwise; leaves (timed out, dismissed, closed by its app) with them travelling back
// anticlockwise while it fades, then removes its row.
//
// The notification object can be destroyed while the card is still leaving, so the
// card draws from its own copy of the content (sync()).
Rectangle {
    id: card
    required property int nid
    required property int index
    property real dpr: 1
    readonly property var notif: NotificationService.notification(nid)

    // ---- content copy ----
    property string appName: ""
    property string appIcon: ""
    property string image: ""
    property string summary: ""
    property string body: ""
    property bool critical: false
    property bool resident: false
    property real progress: -1
    property var actions: []
    property bool hasDefault: false
    // An icon name or path as an image URL ("" when there is no such icon).
    function iconUrl(i) {
        if (!i)
            return ""
        if (i.startsWith("image://icon/"))
            i = i.slice("image://icon/".length)
        if (i.startsWith("/"))
            return "file://" + i
        if (i.includes("://"))
            return i
        return Quickshell.iconPath(i, true)
    }
    function sync() {
        const n = notif
        if (!n)
            return
        appName = n.appName || ""
        // The app icon for the app line; an image (or an icon given as the image) beside
        // the text. Icon names that don't resolve are left out.
        appIcon = iconUrl(n.appIcon || "")
        image = (n.image || "").startsWith("image://icon/") ? iconUrl(n.image) : (n.image || "")
        if (image === appIcon)
            image = ""
        summary = n.summary || ""
        body = n.body || ""
        critical = n.urgency === 2
        resident = n.resident
        const v = n.hints ? n.hints.value : undefined
        progress = v === undefined || v === null ? -1 : Math.max(0, Math.min(1, Number(v) / 100))
        const list = n.actions || []
        hasDefault = list.some(a => a.identifier === "default")
        actions = list.filter(a => a.identifier !== "default" && a.text !== "").map(a => ({
                    "id": a.identifier,
                    "text": a.text
                }))
    }
    Connections {
        target: card.notif
        ignoreUnknownSignals: true
        function onSummaryChanged() {
            card.sync()
        }
        function onBodyChanged() {
            card.sync()
        }
        function onActionsChanged() {
            card.sync()
        }
        function onHintsChanged() {
            card.sync()
        }
        function onImageChanged() {
            card.sync()
        }
        function onUrgencyChanged() {
            card.sync()
        }
        // Closed by its app (or the server): animate out.
        function onClosed(reason) {
            card.leave("")
        }
    }
    Connections {
        target: NotificationService
        function onRefreshed(id) {
            if (id === card.nid) {
                card.sync()
                life.restart()
            }
        }
    }

    // ---- lifetime ----
    readonly property bool visibleSlot: index < NotificationService.maxVisible
    readonly property int timeout: critical ? 0 : NotificationService.defaultTimeout
    Timer {
        id: life
        interval: card.timeout
        running: card.timeout > 0 && !card.leaving && !hover.hovered && card.visibleSlot
        onTriggered: card.leave("expire")
    }

    // 0 = gone (off to the right, transparent), 1 = shown.
    property real shown: 0
    property bool leaving: false
    // What to tell the server once gone: "expire", "dismiss" or "" (already closed).
    property string ending: ""
    Component.onCompleted: {
        sync()
        enter.start()
        frame.sweepDuration = Theme.morphDuration + 350
        frame.sweep(1)
    }
    function leave(how) {
        if (leaving)
            return
        leaving = true
        ending = how
        enter.stop()
        frame.sweepDuration = exit.duration
        frame.sweep(-1)
        exit.start()
    }
    NumberAnimation {
        id: enter
        target: card
        property: "shown"
        to: 1
        duration: 280
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: exit
        target: card
        property: "shown"
        to: 0
        duration: Theme.morphDuration
        easing.type: Easing.Linear
        onFinished: {
            const n = card.notif
            if (n && card.ending === "expire")
                n.expire()
            else if (n && card.ending === "dismiss")
                n.dismiss()
            NotificationService.remove(card.nid)
        }
    }
    // Leaving, it stays put (so the brackets can be seen travelling) and only fades and
    // slides away over the last part.
    readonly property real fade: leaving ? Math.min(1, shown / 0.4) : shown
    opacity: fade
    transform: Translate {
        x: Math.round(16 * (1 - card.fade) * card.dpr) / card.dpr
    }

    // ---- look ----
    readonly property color accent: critical ? Theme.danger : Theme.highlight
    readonly property real pad: 14
    width: 380
    height: Theme.px(column.implicitHeight + 2 * pad, dpr)
    visible: visibleSlot
    color: Theme.surface
    Frame {
        id: frame
        border.color: card.critical ? Theme.alpha(Theme.danger, 0.6) : Theme.border
        cornerColor: card.accent
    }
    HoverHandler {
        id: hover
    }
    // Click: the default action, if any; otherwise just dismiss.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            const n = card.notif
            if (n && card.hasDefault) {
                const a = n.actions.find(x => x.identifier === "default")
                if (a)
                    a.invoke()
                if (card.resident)
                    return
            }
            card.leave("dismiss")
        }
    }

    Column {
        id: column
        x: card.pad
        y: card.pad
        width: card.width - 2 * card.pad
        spacing: 8

        // App line: icon, name, close.
        Item {
            width: parent.width
            height: 16
            IconImage {
                id: appIconImage
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 14
                visible: card.appIcon !== ""
                source: card.appIcon
            }
            Text {
                anchors.left: appIconImage.visible ? appIconImage.right : parent.left
                anchors.leftMargin: appIconImage.visible ? 8 : 0
                anchors.right: closeButton.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                text: (card.critical ? "! " : "") + (card.appName || "notification")
                color: card.critical ? Theme.danger : Theme.muted
                font.family: Theme.fontFamily
                font.pointSize: Theme.pt(9)
                font.capitalization: Font.AllLowercase
            }
            Text {
                id: closeButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: "[×]"
                color: closeArea.containsMouse ? Theme.text : Theme.muted
                font.family: Theme.fontFamily
                font.pointSize: Theme.pt(9)
                MouseArea {
                    id: closeArea
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.leave("dismiss")
                }
            }
        }

        // Image beside the text.
        Item {
            width: parent.width
            height: Math.max(textColumn.implicitHeight, imageBox.visible ? imageBox.height : 0)
            Rectangle {
                id: imageBox
                visible: card.image !== ""
                width: 48
                height: 48
                color: Theme.raised
                border.width: 1
                border.color: Theme.borderSubtle
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: card.image
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    smooth: true
                    mipmap: true
                    sourceSize.width: 96
                    sourceSize.height: 96
                }
            }
            Column {
                id: textColumn
                x: imageBox.visible ? imageBox.width + 12 : 0
                width: parent.width - x
                spacing: 4
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: card.summary
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.pt(18)
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: card.body
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    maximumLineCount: 5
                    elide: Text.ElideRight
                    color: Theme.foreground
                    linkColor: Theme.highlight
                    lineHeight: 1.15
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.pt(9)
                }
            }
        }

        // Progress hint ("value", 0-100).
        CellMeter {
            visible: card.progress >= 0
            width: parent.width
            frac: card.progress
            fill: card.accent
        }

        // Actions.
        Flow {
            visible: card.actions.length > 0
            width: parent.width
            spacing: 6
            Repeater {
                model: card.actions
                Rectangle {
                    id: actionButton
                    required property var modelData
                    width: actionLabel.implicitWidth + 20
                    height: 24
                    color: actionArea.containsMouse ? Theme.alpha(card.accent, 0.14) : Theme.alpha(Theme.raised, 0.6)
                    border.width: 1
                    border.color: actionArea.containsMouse ? card.accent : Theme.borderSubtle
                    Text {
                        id: actionLabel
                        anchors.centerIn: parent
                        text: actionArea.containsMouse ? "[" + actionButton.modelData.text + "]" : actionButton.modelData.text
                        color: actionArea.containsMouse ? Theme.text : Theme.foreground
                        font.family: Theme.fontFamily
                        font.pointSize: Theme.pt(9)
                        font.capitalization: Font.AllLowercase
                    }
                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            const n = card.notif
                            const a = n ? n.actions.find(x => x.identifier === actionButton.modelData.id) : null
                            if (a)
                                a.invoke()
                            if (!card.resident)
                                card.leave("dismiss")
                        }
                    }
                }
            }
        }
    }
}
