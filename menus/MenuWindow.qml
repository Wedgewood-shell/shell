import QtQuick
import Quickshell
import ".."
import Quickshell.Wayland

PanelWindow {
    id: win
    readonly property bool open: OverlayController.launcherOpen
    readonly property var pages: ({
            apps: appsPage,
            windows: windowsPage,
            audio: audioPage,
            wifi: wifiPage,
            bluetooth: bluetoothPage,
            camera: cameraPage,
            capture: capturePage,
            display: displayPage,
            power: powerPage,
            session: sessionPage,
            address: addressPage,
            hyprbeam: hyprbeamPage,
            media: mediaPage
        })
    readonly property var page: menuLoader.item
    // The page actually shown. Switching menus while open fades the old page out, swaps it,
    // and fades the new one in inside the same pill, instead of replacing it abruptly.
    property string shownMode: OverlayController.launcherMode
    property real switchFade: 1
    Connections {
        target: OverlayController
        function onLauncherModeChanged() {
            if (win.open)
                pillFrame.sweep(1)
            if (win.open && win.visible && win.shownMode !== OverlayController.launcherMode)
                switchAnimation.restart()
            else {
                switchAnimation.stop()
                win.shownMode = OverlayController.launcherMode
                win.switchFade = 1
            }
        }
    }
    SequentialAnimation {
        id: switchAnimation
        NumberAnimation {
            target: win
            property: "switchFade"
            to: 0
            duration: 90
            easing.type: Easing.InQuad
        }
        ScriptAction {
            script: win.shownMode = OverlayController.launcherMode
        }
        NumberAnimation {
            target: win
            property: "switchFade"
            to: 1
            duration: 180
            easing.type: Easing.OutQuad
        }
    }
    readonly property real closedWidth: OverlayController.islandWidths[screen ? screen.name : OverlayController.launcherScreen] ?? 300
    // Where the bar's island sits (off centre while chips are beside it). The closed
    // pill lies exactly over it and moves to the centre with the same progress as
    // its width, so the morph stays one shape.
    readonly property real closedOffset: OverlayController.islandOffsets[screen ? screen.name : OverlayController.launcherScreen] ?? 0
    readonly property real pillOffset: inPlace ? closedOffset : closedOffset * (1 - morphT)
    // How far the pill is from closed (0) to open (1): its morph progress, read off
    // whichever dimension changes more (either can be nearly equal).
    readonly property real morphT: {
        const dw = geometry.expandedWidth - geometry.collapsedWidth
        const dh = geometry.expandedHeight - geometry.collapsedHeight
        const t = Math.abs(dw) >= Math.abs(dh) ? (Math.abs(dw) < 0.5 ? openness : (geometry.width - geometry.collapsedWidth) / dw) : (geometry.height - geometry.collapsedHeight) / dh
        return Math.max(0, Math.min(1, t))
    }
    screen: Quickshell.screens.find(s => s.name === OverlayController.launcherScreen) ?? Quickshell.screens[0]
    visible: open || handoff.retained
    onVisibleChanged: OverlayController.launcherMapped = visible
    color: "transparent"
    // As wide as the output, so the pill can sit anywhere along the bar (off centre
    // with chips, or grown from a chip), centred on the output's (whole-pixel) centre.
    anchors.top: true
    anchors.left: true
    anchors.right: true
    // Whole device pixels too, or niri rescales (and blurs) the buffer.
    implicitHeight: Theme.surfaceSize(Theme.topMargin + Math.max(640, layoutHeight + 64 + detailSpace), devicePixelRatio)
    // On a compact bar (see Bar.qml) the closed pill matches the shrunken island, and
    // grows to full size and position as the menu opens.
    BarModeFollower {
        id: mode
        output: win.screen ? win.screen.name : ""
        outputWidth: win.screen ? win.screen.width : 0
        outputHeight: win.screen ? win.screen.height : 0
    }
    readonly property real c: mode.c
    property real openness: open ? 1 : 0
    Behavior on openness {
        NumberAnimation {
            duration: win.open ? Theme.morphDuration : win.closeDuration
            easing.type: Easing.InOutCubic
        }
    }
    readonly property bool inPlace: page !== null && page.inPlace
    readonly property real closedC: inPlace ? c : c * (1 - openness)
    // Grows only while a page has a detail surface; then stays put while it is shown.
    readonly property real detailSpace: page && page.detail ? page.detailHeight + detailGap : 0
    readonly property int detailGap: 12
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "island-launcher"
    // The address editor only asks for the keyboard (niri gives it when
    // the window maps), so a click on another window or a niri focus action
    // takes it away, and the editor then closes (see addressHadKeyboard).
    // The other menus keep it until they close.
    // Opened on hover (the media player), the keyboard stays where it was.
    WlrLayershell.keyboardFocus: !open || OverlayController.launcherHover ? WlrKeyboardFocus.None : OverlayController.launcherMode === "address" ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
    readonly property bool keyboardActive: pill.Window.active
    property bool addressHadKeyboard: false
    onKeyboardActiveChanged: {
        if (!open || OverlayController.launcherMode !== "address")
            return
        if (keyboardActive)
            addressHadKeyboard = true
        else if (addressHadKeyboard)
            OverlayController.launcherOpen = false
    }
    mask: Region {
        item: win.open ? pill : null
        Region {
            item: win.open && detailLoader.item && detailLoader.item.opacity > 0 ? detailLoader.item : null
        }
    }
    property real layoutWidth: 620
    property real layoutHeight: Theme.barHeight
    readonly property int closeDuration: 400
    function syncLayout() {
        if (open && page) {
            layoutWidth = page.contentWidth
            layoutHeight = page.contentHeight
        }
    }
    Connections {
        target: win.page
        function onContentWidthChanged() {
            win.syncLayout()
        }
        function onContentHeightChanged() {
            win.syncLayout()
        }
    }
    IslandMorph {
        id: geometry
        expanded: win.open
        // Snapped to whole pixels (the pill is centred on one), matching the bar island.
        collapsedWidth: win.closedWidth
        collapsedHeight: Theme.px(Theme.barHeight, win.devicePixelRatio)
        expandedWidth: Theme.pxEven(win.layoutWidth, win.devicePixelRatio)
        expandedHeight: Theme.px(win.layoutHeight, win.devicePixelRatio)
        duration: win.open ? Theme.morphDuration : win.closeDuration
        expandedRadius: win.inPlace && win.layoutHeight <= Theme.barHeight + 1 ? Theme.closedRadius : Theme.openRadius
    }
    IslandHandoff {
        id: handoff
        surface: win
        expanded: win.open
        collapsedHeight: geometry.collapsedHeight
        currentHeight: pill.height
        expandedHeight: win.layoutHeight
        morphing: geometry.running
        onCoveredChanged: OverlayController.launcherBusy = covered
    }
    function prepare() {
        if (!page)
            return
        field.text = page.initialText
        page.refresh()
        syncLayout()
        field.forceActiveFocus()
        if (page.initialText)
            field.selectAll()
    }
    onPageChanged: if (open)
        prepare()
    onOpenChanged: {
        // Closing, the spin lands with the collapse: the menu hands over to the bar's
        // island (which sits at rest) as soon as the morph ends, which would cut off a
        // longer spin mid-way.
        pillFrame.sweepDuration = open ? Theme.morphDuration + 350 : win.closeDuration
        pillFrame.sweep(open ? 1 : -1)
        hoverSeen = false
        addressHadKeyboard = open && keyboardActive
        if (open)
            prepare()
    }
    Connections {
        target: Synergy
        function onEditorRestart() {
            if (win.open && OverlayController.launcherMode === "address")
                win.prepare()
        }
    }
    // What was typed: the page's query. The field can instead show the highlighted
    // result's text (MenuPage.previewFor, as browser address bars do), which is not a
    // query; moving back to a row without one restores the typed text.
    property string typed: ""
    property bool previewing: false
    function showText(t) {
        previewing = true
        field.text = t
        previewing = false
    }
    Connections {
        target: win.page
        function onCurrentIndexChanged() {
            const t = win.page.previewFor(win.page.currentIndex)
            if (t !== "")
                win.showText(t)
            else if (field.text !== win.typed)
                win.showText(win.typed)
        }
        function onClearQuery() {
            field.text = ""
            field.forceActiveFocus()
        }
        function onSetQuery(text) {
            field.text = text
            field.forceActiveFocus()
        }
    }
    // As drawn: scaled about its centre on a compact bar.
    readonly property real pillCenter: pill.x + pill.width / 2 - contentItem.width / 2
    readonly property real pillHalf: pill.width * pillScale.xScale / 2
    readonly property real pillLeft: visible ? pillCenter - pillHalf : 0
    readonly property real pillRight: visible ? pillCenter + pillHalf : 0
    onPillLeftChanged: OverlayController.menuLeft = pillLeft
    onPillRightChanged: OverlayController.menuRight = pillRight
    Rectangle {
        id: pill
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: win.pillOffset
        anchors.alignWhenCentered: false   // see Bar.qml; the width is pixel-snapped
        // Closed on a compact bar it matches the bar's island exactly (see Bar.qml).
        y: Theme.topMargin + (Theme.compactTopFor(geometry.collapsedHeight, win.devicePixelRatio) - Theme.topMargin) * win.closedC
        transform: Scale {
            id: pillScale
            origin.x: pill.width / 2
            xScale: 1 + (Theme.compactLengthEven(pill.width, win.devicePixelRatio) / Math.max(1, pill.width) - 1) * win.closedC
            yScale: 1 + (Theme.compactLength(pill.height, win.devicePixelRatio) / Math.max(1, pill.height) - 1) * win.closedC
        }
        clip: true
        radius: geometry.radius
        color: Theme.surface
        // Border as a Frame above the island and the page, so neither can cover it.
        border.width: 0
        width: geometry.width
        height: geometry.height
        opacity: 1
        // The corner brackets spin round the border: clockwise as the menu opens or
        // switches page (including editing the address and expanding the player),
        // anticlockwise as it closes.
        Frame {
            id: pillFrame
        }
        // Closes a hover-opened menu shortly after the pointer leaves it (allowing a
        // moment for the pointer to enter the newly mapped surface).
        HoverHandler {
            id: pillHover
            onHoveredChanged: if (hovered)
                win.hoverSeen = true
        }
        // See MenuPage.overlay. Above the island copy and the page, below the Frame.
        Item {
            id: pageOverlay
            anchors.fill: parent
            z: 2
            readonly property real islandHeight: geometry.collapsedHeight
        }
        // The media player keeps the island's track progress around its border, traced
        // around the growing shape.
        PerimeterProgress {
            anchors.fill: parent
            z: 101    // on the border, above the Frame
            visible: win.shownMode === "media" && MediaService.player !== null
            radius: geometry.radius
            value: MediaService.progress
            color: MediaService.playing ? Theme.highlight : Theme.alpha(Theme.highlight, 0.4)
        }
        Island {
            islandState: IslandState { output: win.screen?.name || "" }
            // The media player morphs the island's album art and title itself (MediaMenu).
            mediaHeroes: win.shownMode !== "media"
            showProgress: false
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            width: parent.width
            height: geometry.collapsedHeight
            dpr: win.devicePixelRatio
            color: "transparent"
            framed: false
            opacity: handoff.islandOpacity
            Behavior on opacity {
                enabled: win.open
                NumberAnimation {
                    duration: 120
                }
            }
        }
        Item {
            id: content
            enabled: win.open
            width: win.layoutWidth
            height: win.layoutHeight
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            opacity: handoff.contentOpacity
            Behavior on opacity {
                enabled: win.open
                NumberAnimation {
                    duration: 260
                }
            }
            Loader {
                id: menuLoader
                anchors.fill: parent
                // Above the (mostly invisible) header row so pages can use the top band for clicks.
                z: 1
                sourceComponent: win.pages[win.shownMode] || appsPage
                opacity: win.switchFade
                onLoaded: {
                    item.overlay = pageOverlay
                    item.morph = Qt.binding(() => win.morphT)
                    item.query = Qt.binding(() => win.typed)
                    if (win.open)
                        win.prepare()
                }
            }
            Rectangle {
                x: 14
                y: 42
                width: parent.width - 28
                height: 1
                color: Theme.raised
                opacity: win.switchFade
                visible: (win.page && win.page.showHeader && win.page.showDivider)
            }
            Row {
                id: header
                x: 18
                height: 42
                // In place, the same metrics as the island's view (AddressView), so the
                // text does not move or change when editing starts.
                spacing: win.inPlace ? 10 : 12
                opacity: (win.page && win.page.showHeader) ? win.switchFade : 0
                Text {
                    id: headerGlyph
                    anchors.verticalCenter: parent.verticalCenter
                    text: (win.page ? win.page.glyph : "")
                    color: win.page ? win.page.glyphColor : Theme.highlight
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.pt(win.inPlace ? 18 : 17)
                    font.weight: win.inPlace ? Font.DemiBold : Font.Normal
                }
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: win.inPlace ? content.width - header.x - headerGlyph.width - header.spacing - 18 : content.width - 80
                    height: win.inPlace ? 30 : 24
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        elide: Text.ElideRight
                        visible: field.text.length === 0
                        text: (win.page ? win.page.title : "")
                        font.weight: (win.page && win.page.tiles) ? Font.DemiBold : Font.Normal
                        color: Theme.muted
                        font.family: Theme.fontFamily
                        font.pointSize: Theme.pt(win.inPlace ? 18 : 15)
                    }
                    // Inline autocompletion (MenuPage.completion), drawn as selected text
                    // after the cursor; the field itself holds only what was typed.
                    readonly property bool completing: win.page !== null && win.page.completion !== "" && field.text === win.typed && field.activeFocus && field.selectedText === "" && field.cursorPosition === field.length
                    Rectangle {
                        visible: parent.completing
                        x: field.cursorRectangle.x
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(0, Math.min(completionText.implicitWidth, parent.width - x))
                        height: completionText.implicitHeight
                        color: field.selectionColor
                        clip: true
                        Text {
                            id: completionText
                            text: win.page ? win.page.completion : ""
                            font: field.font
                            color: field.selectedTextColor
                        }
                    }
                    SearchField {
                        id: field
                        anchors.fill: parent
                        onTextChanged: if (!win.previewing)
                            win.typed = text
                        font.pointSize: Theme.pt(win.inPlace ? 18 : 15)
                        font.weight: win.inPlace ? Font.DemiBold : Font.Normal
                        readOnly: (win.page && win.page.inputReadOnly)
                        echoMode: (win.page && win.page.password) ? TextInput.Password : TextInput.Normal
                        Keys.onPressed: event => {
                            if (!win.page)
                                return
                            if (parent.completing) {
                                if ([Qt.Key_Tab, Qt.Key_Right, Qt.Key_End].includes(event.key) && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier))) {
                                    field.text += win.page.completion
                                    event.accepted = true
                                    return
                                }
                                if ([Qt.Key_Backspace, Qt.Key_Delete, Qt.Key_Escape].includes(event.key)) {
                                    win.page.dismissCompletion()
                                    event.accepted = true
                                    return
                                }
                            }
                            if ((win.page.handleEvent && win.page.handleEvent(event)) || win.page.handleKey(event.key)) {
                                event.accepted = true
                                return
                            }
                            if (event.key === Qt.Key_Escape && field.text !== win.typed)
                                win.page.currentIndex = 0    // back to what was typed
                            else if (event.key === Qt.Key_Escape)
                                OverlayController.launcherOpen = false
                            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                win.page.submit()
                            else if (event.key === Qt.Key_Down || (win.page.tiles && event.key === Qt.Key_Right) || ((event.modifiers & Qt.ControlModifier) && [Qt.Key_N, Qt.Key_J].includes(event.key)))
                                win.page.navigate(1)
                            else if (event.key === Qt.Key_Up || (win.page.tiles && event.key === Qt.Key_Left) || ((event.modifiers & Qt.ControlModifier) && [Qt.Key_P, Qt.Key_K].includes(event.key)))
                                win.page.navigate(-1)
                            else
                                return
                            event.accepted = true
                        }
                    }
                }
            }
        }
    }
    Loader {
        id: detailLoader
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: pill.bottom
        anchors.topMargin: win.detailGap
        active: win.page !== null && win.page.detail !== null
        sourceComponent: win.page ? win.page.detail : null
    }
    property bool hoverSeen: false
    Timer {
        interval: win.hoverSeen ? 450 : 2500
        running: win.open && OverlayController.launcherHover && !pillHover.hovered
        onTriggered: OverlayController.launcherOpen = false
    }
    Component {
        id: mediaPage
        MediaMenu {}
    }
    Component {
        id: addressPage
        AddressMenu {}
    }
    Component {
        id: hyprbeamPage
        HyprbeamMenu {}
    }
    Component {
        id: appsPage
        AppsMenu {}
    }
    Component {
        id: windowsPage
        WindowsMenu {}
    }
    Component {
        id: audioPage
        AudioMenu {}
    }
    Component {
        id: wifiPage
        WifiMenu {}
    }
    Component {
        id: bluetoothPage
        BluetoothMenu {}
    }
    Component {
        id: cameraPage
        CameraMenu {}
    }
    Component {
        id: capturePage
        CaptureMenu {}
    }
    Component {
        id: displayPage
        DisplayMenu {}
    }
    Component {
        id: powerPage
        PowerProfileMenu {}
    }
    Component {
        id: sessionPage
        SessionMenu {}
    }
}
