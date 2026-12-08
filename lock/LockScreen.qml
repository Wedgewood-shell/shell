pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import ".."

// The shell's lock screen on one output. One `progress` value morphs a pill from exactly
// where the bar's island is (0) into the centred unlock dialog (1): position, size and
// radius together, the island's content fading out as the dialog's fades in, and the
// dialog's clock growing out of the island's. Unlocking runs it back into the island.
Item {
    id: screenRoot

    required property string screenName
    required property var shellLock
    readonly property var session: shellLock.session

    // Where the bar's island is (see LockController.placement): followed until the dialog
    // collapses back into it, then read once more. (The surface's screen is known only after
    // it is created.) Without a bar, where it would be.
    function placement(): var {
        return LockController.placement(screenName) ?? {
            x: (width - Theme.islandBaseWidth) / 2, y: Theme.topMargin, c: 0, dpr: 1, width: Theme.islandBaseWidth
        };
    }
    property var place: LockController.islands, placement()
    function refreshPlace(): void {
        place = placement();
    }

    // 0: the island; 1: the dialog. Animated by `expand()`/`collapse()`, driven by ShellLock.
    property real progress: 0
    readonly property bool expanded: shellLock.expanded
    onExpandedChanged: expanded ? expand() : collapse()
    function expand(): void {
        morph.stop();
        morph.easing.type = Easing.OutBack;
        morph.duration = 520;
        morph.to = 1;
        morph.start();
        // The corner brackets travel round as the island grows into the dialog.
        cardFrame.sweepDuration = 650;
        cardFrame.sweep(1);
    }
    function collapse(): void {
        refreshPlace();
        morph.stop();
        morph.easing.type = Easing.InOutCubic;
        morph.duration = Theme.morphDuration;
        morph.to = 0;
        morph.start();
        // ...and back the other way as it collapses, landing with the morph, so they are
        // on the corners when the bar's island takes over.
        cardFrame.sweepDuration = Theme.morphDuration;
        cardFrame.sweep(-1);
    }
    NumberAnimation {
        id: morph
        target: screenRoot
        property: "progress"
        easing.overshoot: 0.8
    }
    readonly property bool morphing: morph.running

    function clamp01(x: real): real { return Math.max(0, Math.min(1, x)); }
    function lerp(a: real, b: real, t: real): real { return a + (b - a) * t; }
    readonly property real p: progress
    readonly property real pc: clamp01(progress)

    // The island's rectangle on screen.
    readonly property real x0: place && replica.item ? place.x + replica.item.visualLeft : 0
    readonly property real y0: place && replica.item ? place.y + replica.item.visualTop : 0
    readonly property real w0: replica.item ? replica.item.visualWidth : Theme.islandBaseWidth
    readonly property real h0: replica.item ? replica.item.visualHeight : Theme.barHeight
    readonly property real r0: replica.item ? replica.item.visualRadius : Theme.closedRadius
    // The dialog's.
    readonly property real pad: 26
    readonly property real w1: Math.min(372, width - 32)
    property real h1: Math.min(height - 32, content.implicitHeight + 2 * pad)
    // Grows smoothly when, for example, a message appears.
    Behavior on h1 {
        enabled: screenRoot.expanded && !screenRoot.morphing
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    readonly property real x1: Math.round((width - w1) / 2)
    readonly property real y1: Math.round((height - h1) / 2 - height * 0.03)

    // Whole-UI fade for locks nobody watched start (boot, wake, a restarted shell).
    opacity: shellLock.fadeIn && !shown ? 0 : 1
    property bool shown: false
    Behavior on opacity {
        NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
    }

    Component.onCompleted: {
        shown = true;
        if (expanded)
            expand();
    }

    // Collapsed (a lock started for sleep): any key or click opens the dialog.
    focus: true
    Keys.onPressed: event => {
        if (!screenRoot.expanded) {
            screenRoot.shellLock.expand();
            event.accepted = true;
        }
    }
    MouseArea {
        anchors.fill: parent
        enabled: !screenRoot.expanded
        onClicked: screenRoot.shellLock.expand()
    }

    // The pill that becomes the dialog. Drawn from slightly after the start, so that at 0
    // only the island copy shows, pixel for pixel as the bar draws it.
    Rectangle {
        id: card
        // Edges on whole device pixels (a centred 372 px dialog lands on half pixels at
        // 1.25 scale, which smears its 1 px border). The island end is already snapped.
        readonly property real dpr: Window.window ? Window.window.devicePixelRatio : 1
        x: Theme.px(screenRoot.lerp(screenRoot.x0, screenRoot.x1, screenRoot.p), dpr)
        y: Theme.px(screenRoot.lerp(screenRoot.y0, screenRoot.y1, screenRoot.p), dpr)
        width: Math.max(1, Theme.px(screenRoot.lerp(screenRoot.x0 + screenRoot.w0, screenRoot.x1 + screenRoot.w1, screenRoot.p), dpr) - x)
        height: Math.max(1, Theme.px(screenRoot.lerp(screenRoot.y0 + screenRoot.h0, screenRoot.y1 + screenRoot.h1, screenRoot.p), dpr) - y)
        radius: screenRoot.lerp(screenRoot.r0, Theme.openRadius, screenRoot.pc)
        color: Theme.surface
        border.width: 0
        opacity: screenRoot.clamp01(screenRoot.p / 0.04)
        clip: true
        Frame {
            id: cardFrame
        }

        // The dialog's clock grows out of the island's, from its centre.
        Text {
            id: bigClock
            readonly property real q: screenRoot.clamp01(screenRoot.p / 0.7)
            anchors.horizontalCenter: parent.horizontalCenter
            y: screenRoot.lerp(screenRoot.h0 / 2 - height / 2, content.y + clockSlot.y, q)
            scale: screenRoot.lerp(0.26, 1, q)
            opacity: screenRoot.clamp01((screenRoot.p - 0.04) / 0.3)
            text: Qt.formatDateTime(screenRoot.shellLock.now, "HH:mm")
            color: Theme.text
            font.family: Theme.fontFamily
            font.features: Theme.tabularFigures
            font.pointSize: Theme.pt(76)
        }

        ColumnLayout {
            id: content
            width: screenRoot.w1 - 2 * screenRoot.pad
            x: Math.round((card.width - width) / 2)
            y: screenRoot.pad
            spacing: 12
            opacity: screenRoot.clamp01((screenRoot.p - 0.45) / 0.55)
            enabled: screenRoot.expanded && !screenRoot.morphing

            Item {
                id: clockSlot
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: bigClock.implicitWidth
                implicitHeight: bigClock.implicitHeight - 10
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                Layout.bottomMargin: 10
                text: Qt.formatDateTime(screenRoot.shellLock.now, "dddd, d MMMM")
                color: Theme.muted
                font.family: Theme.fontFamily
                font.pointSize: Theme.pt(15)
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.bottomMargin: 4
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 40
                    Layout.preferredHeight: 40
                    radius: Theme.closedRadius
                    color: Theme.raised
                    border.color: Theme.borderSubtle
                    Text {
                        anchors.centerIn: parent
                        text: screenRoot.shellLock.account.slice(0, 1).toUpperCase()
                        color: Theme.highlight
                        font.family: Theme.fontFamily
                        font.weight: Font.DemiBold
                        font.pointSize: Theme.pt(17)
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: screenRoot.shellLock.account
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.weight: Font.DemiBold
                        font.pointSize: Theme.pt(16)
                    }
                    Text {
                        text: qsTr("Session locked")
                        color: Theme.muted
                        font.family: Theme.fontFamily
                        font.pointSize: Theme.pt(13)
                    }
                }
            }

            TextField {
                id: field
                objectName: "passwordField"
                readonly property bool actionOnly: !screenRoot.session.waitingForResponse
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                leftPadding: 13
                rightPadding: 13
                visible: !actionOnly
                enabled: screenRoot.shellLock.acceptingInput
                placeholderText: screenRoot.session.prompt
                Accessible.name: placeholderText
                passwordCharacter: "*"
                echoMode: screenRoot.session.secretPrompt ? TextInput.Password : TextInput.Normal
                inputMethodHints: (screenRoot.session.secretPrompt ? Qt.ImhHiddenText | Qt.ImhSensitiveData : Qt.ImhNone)
                                  | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                color: Theme.text
                placeholderTextColor: Theme.muted
                selectionColor: Theme.highlight
                selectedTextColor: Theme.background
                font.family: Theme.fontFamily
                font.pointSize: Theme.pt(14)
                selectByMouse: true
                function takeFocus(): void {
                    if (enabled && visible && content.enabled)
                        forceActiveFocus();
                }
                onEnabledChanged: { clear(); takeFocus(); }
                onVisibleChanged: { clear(); takeFocus(); }
                onAccepted: screenRoot.submit()
                background: Rectangle {
                    radius: 0
                    color: Theme.raised
                    border.color: field.activeFocus ? Theme.highlight : Theme.borderSubtle
                }
            }

            Button {
                id: action
                objectName: "submitButton"
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                text: screenRoot.session.pamActive && !screenRoot.session.waitingForResponse ? qsTr("Authenticating…")
                      : screenRoot.session.feedbackIsError ? qsTr("Try again") : qsTr("Unlock")
                enabled: screenRoot.shellLock.acceptingInput && (field.actionOnly || field.length > 0)
                font.family: Theme.fontFamily
                font.pointSize: Theme.pt(14)
                font.weight: Font.DemiBold
                onClicked: screenRoot.submit()
                Keys.onReturnPressed: screenRoot.submit()
                Keys.onEnterPressed: screenRoot.submit()
                contentItem: Text {
                    text: action.text
                    font: action.font
                    color: action.enabled ? Theme.background : Theme.muted
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: 0
                    color: !action.enabled ? Theme.raised
                           : action.down ? Qt.darker(Theme.highlight, 1.15)
                           : action.hovered ? Qt.lighter(Theme.highlight, 1.12) : Theme.highlight
                    border.color: action.activeFocus ? Theme.text : "transparent"
                    border.width: 2
                }
            }

            Text {
                objectName: "feedback"
                Layout.fillWidth: true
                visible: text.length > 0
                text: screenRoot.session.secure ? screenRoot.session.feedback
                      : screenRoot.slowSecure ? qsTr("Securing your session…") : ""
                textFormat: Text.PlainText
                color: screenRoot.session.feedbackIsError ? Theme.danger : Theme.muted
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                font.family: Theme.fontFamily
                font.pointSize: Theme.pt(12)
            }
        }
    }

    // niri confirms the lock after its transition (350 ms); say so only if it takes longer.
    property bool slowSecure: false
    Timer {
        interval: 1000
        running: !screenRoot.session.secure
        onTriggered: screenRoot.slowSecure = true
    }

    // Start PAM (when nothing is pending), or answer its prompt.
    function submit(): void {
        if (!shellLock.acceptingInput || (!field.actionOnly && field.length === 0))
            return;
        const response = field.actionOnly ? "" : field.text;
        field.clear();
        session.submit(response);
    }
    // Focus the dialog once it has opened.
    onMorphingChanged: {
        if (!morphing && expanded) {
            if (field.visible)
                field.takeFocus();
            else
                action.forceActiveFocus();
        }
    }

    // The island copy, exactly over the bar's at 0, riding the pill's top edge as it grows
    // and fading out at once. Before anyone has authenticated (boot, waking), it shows only
    // the clock, never what the island showed (media, an address).
    Loader {
        id: replica
        x: card.x + card.width / 2 - (item ? item.width / 2 : 0)
        y: card.y - (item ? item.visualTop : 0)
        opacity: 1 - screenRoot.clamp01(screenRoot.p / 0.22)
        visible: opacity > 0
        sourceComponent: screenRoot.shellLock.liveIsland ? liveIsland : clockIsland
    }
    Component {
        id: liveIsland
        IslandGroup {
            screenName: screenRoot.screenName
            interactive: false
            c: screenRoot.place ? screenRoot.place.c : 0
            dpr: screenRoot.place ? screenRoot.place.dpr : 1
        }
    }
    Component {
        id: clockIsland
        Pill {
            readonly property real dpr: screenRoot.place ? screenRoot.place.dpr : 1
            // Centred where the bar's island group is.
            readonly property real visualLeft: screenRoot.place ? screenRoot.place.width / 2 - width / 2 : 0
            readonly property real visualTop: 0
            readonly property real visualWidth: width
            readonly property real visualHeight: height
            readonly property real visualRadius: Theme.closedRadius
            width: Theme.pxEven(Theme.islandBaseWidth, dpr)
            height: Theme.px(Theme.barHeight, dpr)
            accent: Theme.border
            color: Theme.surface
            Text {
                anchors.centerIn: parent
                text: SystemService.clockText
                color: Theme.text
                font.family: Theme.fontFamily
                font.features: Theme.tabularFigures
                font.pointSize: Theme.pt(19)
                font.weight: Font.DemiBold
            }
        }
    }
}
