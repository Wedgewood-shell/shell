//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

ShellRoot {
    id: test
    MenuWindow {
        id: menu
        visible: false
    }
    Island {
        id: island
        islandState: presentation
        visible: false
    }
    IslandState {
        id: presentation
        output: NiriService.focusedOutput
    }
    IslandState {
        id: leftIsland
        output: "test-left"
    }
    IslandState {
        id: rightIsland
        output: "test-right"
    }
    // A Synergy address.v1 provider that records the shell's requests (see
    // core/Synergy.qml) and answers completions with `reply`.
    component FakeBrowser: QtObject {
        property string providerId
        property string name: "Fake"
        property string appId: ""
        property bool connected: true
        property var windows: ({})
        property var focusedId: 0
        property var calls: []
        property var reply: null
        signal editorRequested(var window)
        signal suggestionsReady(string requestId, var items)
        function log(c) {
            calls = calls.concat([c])
        }
        function last(cmd) {
            const c = calls.filter(x => x.cmd === cmd)
            return c.length ? c[c.length - 1] : null
        }
        function navigate(w, t) {
            log({ cmd: "navigate", window: w, text: t })
        }
        function complete(w, id, t) {
            log({ cmd: "complete", window: w, id: id, text: t })
            if (reply)
                suggestionsReady(id, reply)
        }
        function newTab(w) {
            log({ cmd: "new_tab", window: w })
        }
        function closeTab(w) {
            log({ cmd: "close_tab", window: w })
        }
        function setEditorOpen(w, o) {
            log({ cmd: "editor", window: w, open: o })
        }
    }
    // An app on the Synergy socket (this test instance's own, see scripts/check.py).
    Socket {
        id: app
        path: Synergy.socketPath
        property var received: []
        function send(o) {
            write((typeof o === "string" ? o : JSON.stringify(o)) + "\n")
            flush()
        }
        onConnectedChanged: if (connected) {
            send({ type: "hello", protocol: 1, app: "Test app", app_id: "test.not-running", capabilities: ["address.v1", "bogus.v9"] })
            send({ type: "windows", windows: [{ id: 5, url: "https://socket.test/", title: "<b>t</b>", tab: 1, focused: true, progress: 7 }] })
        }
        parser: SplitParser {
            onRead: line => {
                const m = JSON.parse(line)
                app.received = app.received.concat([m])
                if (m.type === "complete")
                    app.send({ type: "suggestions", request: m.request, items: [{ contents: "socket.test", fill: "https://socket.test/", type: "history-url", default: true, junk: 1 }] })
            }
        }
    }
    function socketProvider() {
        return Synergy.providers.find(p => p.name === "Test app") || null
    }
    function socketStart() {
        app.connected = true
    }
    function socketChecks() {
        const p = socketProvider()
        check(p !== null, "socket app registers as an address provider")
        const welcome = app.received.find(m => m.type === "welcome")
        check(welcome && welcome.capabilities.length === 1 && welcome.capabilities[0] === "address.v1", "welcome lists only the capabilities the shell knows")
        check(p.windows[5].url === "https://socket.test/" && p.windows[5].progress === 1, "window state arrives (and is sanitised)")
        check(p.focusedId === 0 && Synergy.focusedProvider === null, "focus claim ignored while niri focuses another app")
        Synergy.setTarget(p, 5)
        Synergy.complete("soc")
        app.send("{not json")
        app.send({ type: "dance" })
    }
    function socketReplies() {
        check(app.received.some(m => m.type === "complete" && m.window === 5 && m.text === "soc"), "completion request reaches the app")
        check(Synergy.suggestions.length === 1 && Synergy.suggestions[0].contents === "socket.test" && Synergy.suggestions[0].junk === undefined, "the app's suggestions come back (unknown keys dropped)")
        check(app.received.filter(m => m.type === "error").length === 2, "bad lines get errors, and the connection stays")
        app.connected = false
    }
    function socketGone() {
        check(socketProvider() === null && Synergy.editorProvider === null, "a disconnected app is unregistered and loses the editor")
    }
    FakeBrowser {
        id: browserA
        providerId: "test:a"
    }
    FakeBrowser {
        id: browserB
        providerId: "test:b"
    }
    // Two providers: the island follows focus; the editor stays bound to the window
    // it was opened for; only the latest completion reply from that provider counts;
    // a disconnect drops the target.
    function synergyChecks() {
        const a = browserA, b = browserB
        Synergy.register(a)
        Synergy.register(b)
        Synergy.register(a)
        check(Synergy.providers.filter(p => p === a).length === 1, "a provider registers once")
        a.windows = { 1: { url: "https://a.org/", tab: 1 } }
        a.focusedId = 1
        check(Synergy.focusedProvider === a, "reports the focused provider")
        a.focusedId = 0
        b.windows = { 7: { url: "https://b.org/", tab: 1, loading: true, progress: 0.5 } }
        b.focusedId = 7
        check(Synergy.focusedProvider === b, "focus moves to the other provider")
        b.focusedId = 0
        check(Synergy.focusedProvider === null, "neither provider claims focus")
        Synergy.setTarget(a, 1)
        b.focusedId = 7
        Synergy.complete("goo")
        Synergy.navigate("x")
        check(a.last("complete").window === 1 && a.last("navigate").window === 1 && b.calls.length === 0, "editor keeps its original target when focus moves")
        check(Synergy.editorUrl === "https://a.org/", "editor shows its target's address")
        Synergy.complete("g")
        const stale = a.last("complete").id
        Synergy.complete("go")
        const latest = a.last("complete").id
        a.suggestionsReady(stale, [{ contents: "old" }])
        check(Synergy.suggestions.length === 0, "late completion reply ignored")
        a.suggestionsReady(latest, [{ contents: "new" }])
        b.suggestionsReady(latest, [{ contents: "other" }])
        check(Synergy.suggestions.length === 1 && Synergy.suggestions[0].contents === "new", "only the target provider's latest reply counts")
        Synergy.complete("  ")
        check(Synergy.suggestions.length === 0, "blank input clears completions")
        const before = a.calls.length
        a.connected = false
        Synergy.navigate("y")
        check(Synergy.editorProvider === null && a.calls.length === before, "disconnect drops the target; nothing is retargeted")
        check(Synergy.focusedProvider === b, "the other provider keeps focus")
        a.connected = true
        Synergy.unregister(a)
        Synergy.unregister(b)
        check(Synergy.providers.indexOf(a) < 0 && Synergy.providers.indexOf(b) < 0 && Synergy.focusedProvider === null, "providers unregister")
    }
    function displaySetup() {
        const a = browserA
        a.appId = "test.browser"
        a.windows = {
            1: { id: 1, url: "https://left.test/", loading: true, progress: 0.7 },
            2: { id: 2, url: "https://right.test/" }
        }
        a.focusedId = 1
        Synergy.register(a)
        NiriService.workspaces = {
            1: { id: 1, output: "test-left", is_active: true, is_focused: true, active_window_id: 101 },
            2: { id: 2, output: "test-right", is_active: true, is_focused: false, active_window_id: 201 }
        }
        NiriService.windows = {
            101: { id: 101, app_id: a.appId, workspace_id: 1, is_focused: true },
            201: { id: 201, app_id: "kitty", workspace_id: 2 },
            202: { id: 202, app_id: a.appId, workspace_id: 2 }
        }
        check(!leftIsland.addressTarget && !rightIsland.addressTarget, "unmatched browser windows are not guessed")
    }
    function displayChecks() {
        const a = browserA
        check(leftIsland.addressTarget?.state.url === "https://left.test/" && leftIsland.loading && leftIsland.progress === 0.7, "left island follows its browser, including load progress")
        check(rightIsland.baseMode !== "address" && !rightIsland.loading, "terminal island never copies the browser")
        a.focusedId = 0
        NiriService.handle({ WorkspaceActivated: { id: 2, focused: true } })
        NiriService.handle({ WindowFocusChanged: { id: 201 } })
        check(leftIsland.addressTarget?.window === 1, "browser keeps its address when the terminal gains keyboard focus")
        const prevRecSecs = CaptureService.recSecs
        CaptureService.recSecs = 2
        check(rightIsland.baseMode === "recording", "fresh recording owns the focused terminal's island")
        check(!leftIsland.facts.media && !leftIsland.facts.recording && !leftIsland.recordingChip, "unfocused output hides shared base states and chips")
        NiriService.handle({ WorkspaceActivated: { id: 1, focused: true } })
        check(leftIsland.recordingChip && !rightIsland.facts.recording, "recording status follows focus, collapsing beside the browser")
        NiriService.handle({ WorkspaceActivated: { id: 2, focused: true } })
        CaptureService.recSecs = prevRecSecs
        IslandController.showVolume()
        check(leftIsland.islandMode === "address" && rightIsland.islandMode === "volume", "only the focused island shows the volume alert")
        IslandController.alert = ""
        check(Synergy.openEditor(leftIsland.addressTarget, leftIsland.output), "can edit the unfocused display's browser address")
        check(OverlayController.launcherScreen === leftIsland.output && Synergy.editorWindow === 1, "editor opens on the clicked display and targets its browser")
        check(rightIsland.baseMode !== "address", "editor does not force address on other outputs")
        Synergy.navigate("example")
        check(a.last("navigate").window === 1, "editor actions go to the clicked display's window")
        Synergy.closeEditor()
        NiriService.handle({ WorkspaceActiveWindowChanged: { workspace_id: 2, active_window_id: 202 } })
        check(rightIsland.addressTarget?.state.url === "https://right.test/" && leftIsland.addressTarget?.state.url === "https://left.test/", "two browser windows show different addresses")
        NiriService.handle({ WorkspaceActiveWindowChanged: { workspace_id: 1, active_window_id: null } })
        check(leftIsland.baseMode === "clock", "a display stops showing an address when its local window goes away")
        Synergy.unregister(a)
        check(rightIsland.addressTarget === null, "unregistering clears local addresses")
        a.appId = ""
    }
    function batteryChecks() {
        const previous = { known: BatteryService.acKnown, onBat: BatteryService.onBat, status: BatteryService.batteryStatus }
        try {
            BatteryService.acKnown = true
            BatteryService.onBat = false
            BatteryService.batteryStatus = "Charging"
            check(BatteryService.plugged && BatteryService.charging, "AC charging uses bolt state")
            BatteryService.batteryStatus = "Not charging"
            check(BatteryService.plugged && !BatteryService.charging, "AC charge limit uses plug state")
            BatteryService.batteryStatus = "Full"
            check(BatteryService.plugged && !BatteryService.charging, "full battery on AC uses plug state")
            BatteryService.onBat = true
            BatteryService.batteryStatus = "Charging"
            check(!BatteryService.plugged && !BatteryService.charging, "unplug overrides stale charging status")
            BatteryService.acKnown = false
            BatteryService.batteryStatus = ""
            check(!BatteryService.plugged, "unknown battery status is not treated as plugged in")
        } finally {
            BatteryService.acKnown = previous.known
            BatteryService.onBat = previous.onBat
            BatteryService.batteryStatus = previous.status
        }
    }
    function workspaceChecks() {
        const windows = {}
        for (let i = 0; i < 8; i++)
            windows[100 + i] = {
                id: 100 + i,
                app_id: "kitty",
                workspace_id: i < 7 ? 1 : 2,
                is_focused: i === 0,
                layout: {
                    pos_in_scrolling_layout: [i < 7 ? i : 0, 0],
                    tile_size: [800, 900]
                }
            }
        check(NiriService.computeLayout(1, windows).tiles.length === 7, "offscreen columns retained")
        check(NiriService.computeLayout(2, windows).tiles.length === 1, "layout is per workspace")
        WorkspaceController.pending = ({})
        const before = {
            1: {
                id: 1,
                idx: 1,
                output: "test",
                is_active: true
            }
        }
        WorkspaceController.handle({
            WorkspaceActivated: {
                id: 2
            }
        }, {}, before)
        check(WorkspaceController.pending.switch.from === 1, "workspace pan includes previous workspace")
        WorkspaceController.pending = ({})
        NiriService.windows = {
            11: {
                id: 11,
                workspace_id: 1,
                is_focused: true
            }
        }
        WorkspaceController.handle({
            WindowFocusChanged: {
                id: 11
            }
        }, {
            10: {
                id: 10,
                workspace_id: 1,
                is_focused: true
            }
        }, {})
        check(WorkspaceController.pending.focus.id === 11 && WorkspaceController.pending.focus.fromId === 10, "window focus requests horizontal pan")
        WorkspaceController.pending = ({})
    }
    function menuChecks() {
        select("apps")
        check(menu.page.filter("a-nonexistent-application-9988").length === 0, "application filtering")
        select("windows")
        check(menu.page.filter("kitty").length === 1, "window app search")
        select("hyprbeam")
        HyprbeamService.handle({type: "results", id: HyprbeamService.queryId, done: true, items: [
            {id: "apps:firefox.desktop", provider: "apps", title: "Firefox <x>", icon: "firefox", highlights: [0, 1], actions: [{id: "new-window", title: "New Window"}]},
            {id: "calc:4", provider: "calc", title: "4", icon: "/tmp/i.png"}]})
        check(menu.page.results.length === 2 && menu.page.results[1].iconFile === "/tmp/i.png", "hyprbeam results")
        HyprbeamService.handle({type: "results", id: HyprbeamService.queryId, done: true, items: [
            {id: "helide:t:5", provider: "helide", title: "Tab", data: {kind: "browser-tab", tab_id: "5", window_id: "2", url: "https://x.org/"}},
            {id: "apps:firefox.desktop", provider: "apps", title: "Firefox <x>", icon: "firefox", highlights: [0, 1], actions: [{id: "new-window", title: "New Window"}]},
            {id: "calc:4", provider: "calc", title: "4", icon: "/tmp/i.png"}]})
        check(menu.page.results.length === 3 && menu.page.results[0].item.data.kind === "browser-tab", "hyprbeam keeps browser item data")
        HyprbeamService.handle({type: "results", id: HyprbeamService.queryId, done: true, items: [
            {id: "apps:firefox.desktop", provider: "apps", title: "Firefox <x>", icon: "firefox", highlights: [0, 1], actions: [{id: "new-window", title: "New Window"}]},
            {id: "calc:4", provider: "calc", title: "4", icon: "/tmp/i.png"}]})
        check(menu.page.results[0].markup.indexOf("&lt;x&gt;") > 0 && menu.page.results[0].markup.split("<font").length === 3, "hyprbeam highlights")
        HyprbeamService.handle({type: "results", id: HyprbeamService.queryId - 1, done: true, items: []})
        check(menu.page.results.length === 2, "hyprbeam drops stale frames")
        menu.page.currentIndex = 0
        check(menu.page.openActions() && menu.page.results.length === 2 && menu.page.results[1].action === "new-window", "hyprbeam actions list")
        check(menu.page.handleKey(Qt.Key_Escape) && !menu.page.actionsFor && menu.page.results.length === 2, "hyprbeam actions back")
        select("capture")
        check(CaptureService.captureStage === "scope" && CaptureService.captureKind === "screenshot", "capture starts in snap mode")
        check(menu.page.results.length === 3 && menu.page.results[0].scope === "area" && menu.page.results[1].scope === "window" && menu.page.results[2].scope === "screen", "capture tiles ordered area, window, screen")
        check(menu.page.handleKey(Qt.Key_Tab) && CaptureService.captureKind === "video", "tab switches to record")
        check(menu.page.results.length === 3 && menu.page.results[1].scope === "window", "record tiles")
        check(menu.page.handleKey(Qt.Key_Tab) && CaptureService.captureKind === "screenshot", "tab switches back to snap")
        check(menu.page.results.length === 3, "snap tiles after toggle")
        menu.page.currentIndex = 1
        menu.page.handleKey(Qt.Key_Tab)
        check(menu.page.currentIndex === 1, "tab keeps selection on the highlighted tile")
        menu.page.handleKey(Qt.Key_Tab)
        check(menu.page.currentIndex === 1, "tab back keeps selection")
        menu.page.currentIndex = 0
        menu.page.activate(menu.page.results.find(i => i.scope === "window"))
        check(CaptureService.captureStage === "window", "window tile opens window list")
        check(menu.page.results.length === 1, "capture window list populated")
        check(menu.page.handleKey(Qt.Key_Tab) === false, "tab ignored in window list")
        check(menu.page.handleKey(Qt.Key_Escape) && CaptureService.captureStage === "scope", "capture window back to tiles")
        menu.page.activate(menu.page.results.find(i => i.scope === "screen"))
        if (Quickshell.screens.length > 1) {
            check(CaptureService.captureStage === "screen", "screen tile opens display list with several displays")
            check(menu.page.results.length === Quickshell.screens.length, "display list has one row per screen")
            check(menu.page.results.some(i => i.output === menu.page.results[menu.page.currentIndex].output), "display list preselects a screen")
            check(menu.page.handleKey(Qt.Key_Escape) && CaptureService.captureStage === "scope", "display list back to tiles")
        } else {
            check(CaptureService.captureStage === "scope", "single display captures without a list")
        }
        check(!menu.page.handleKey(Qt.Key_Escape), "escape in tiles closes the menu")
        select("session")
        menu.page.activate(menu.page.results.find(i => i.act === "reboot"))
        check(SessionService.sessionStage === "reboot", "reboot submenu")
        check(menu.page.handleKey(Qt.Key_Backspace) && SessionService.sessionStage === "main", "session back")
        DisplayService.externalCount = 1
        select("display")
        menu.page.activate(menu.page.results.find(i => i.act === "extend"))
        check(DisplayService.displayStage === "extend", "display submenu")
        check(menu.page.handleKey(Qt.Key_Escape) && DisplayService.displayStage === "main", "display back")
        browserA.windows = { 1: { url: "https://a.org/" } }
        browserA.reply = [
            { contents: "google.com", default: true, description: "Google", fill: "https://google.com", type: "history-url", url: "https://google.com/" },
            { contents: "google translate", default: false, fill: "google translate", type: "search-suggest", url: "" }
        ]
        Synergy.register(browserA)
        Synergy.setTarget(browserA, 1)
        select("address")
        check(menu.page.initialText === "https://a.org/", "address editor starts with its target's address")
        menu.page.query = "goo"
        check(menu.page.completion === "gle.com", "address inline completion (got '" + menu.page.completion + "')")
        menu.page.query = "GOOG"
        check(menu.page.completion === "le.com", "completion keeps typed case and follows typing")
        menu.page.query = "GOO"
        check(menu.page.completion === "", "no completion after deleting")
        menu.page.query = "GOOg"
        check(menu.page.completion === "le.com", "completion returns when typing again")
        check(menu.page.previewFor(0) === "" && menu.page.previewFor(1) === "google translate", "lower rows preview their text")
        menu.page.currentIndex = 1
        check(menu.page.completion === "", "no completion while another row is highlighted")
        menu.page.query = "goo translate"
        check(menu.page.completion === "", "no completion with spaces (a search)")
        menu.page.submit()
        check(browserA.last("navigate").window === 1 && browserA.last("navigate").text === "https://google.com", "submit navigates the target to the selected suggestion")
        Synergy.unregister(browserA)
        browserA.reply = null
        browserA.calls = []
        select("media")
        check(menu.page.inPlace && !menu.page.showHeader && menu.page.contentWidth === Theme.islandMediaWidth, "media player opens in place at the media island's width")
        check(Theme.trackTime(10) === "0:10" && Theme.trackTime(205) === "3:25" && Theme.trackTime(3725) === "1:02:05", "track time format")
        select("power")
        check(menu.page.results.length === 3, "power profiles")
        select("wifi")
        WifiService.wifiData = {
            current: {
                kind: "none"
            },
            wifi: {
                radio: "enabled",
                connected: false
            },
            networks: [
                {
                    ssid: "Test network",
                    secure: true,
                    saved: false,
                    signal: 80
                }
            ]
        }
        menu.page.refresh()
        menu.page.activate(menu.page.results[0])
        check(WifiService.wifiStage === "password", "Wi-Fi password stage")
        check(menu.page.password && menu.page.handleKey(Qt.Key_Escape), "Wi-Fi back")
        select("bluetooth")
        check(menu.page.handleKey(Qt.Key_Right), "Bluetooth keyboard navigation")
        select("camera")
        check(!menu.page.showHeader && menu.page.contentWidth === 480, "camera page geometry")
        check(!OverlayController.launcherOpen, "smoke checks keep menus closed")
    }
    function niriChecks() {
        NiriService.handle({
            WorkspacesChanged: {
                workspaces: [
                    {
                        id: 1,
                        idx: 1,
                        output: "test",
                        is_active: true,
                        is_focused: true
                    },
                    {
                        id: 2,
                        idx: 2,
                        output: "test"
                    }
                ]
            }
        })
        NiriService.handle({
            WindowsChanged: {
                windows: [
                    {
                        id: 10,
                        title: "Test title",
                        app_id: "kitty",
                        workspace_id: 1,
                        is_focused: true,
                        layout: {
                            pos_in_scrolling_layout: [0, 0],
                            tile_size: [800, 600]
                        }
                    }
                ]
            }
        })
        check(NiriService.windowTitle === "Test title", "shared focused title")
        check(NiriService.windowData[0].ws === 1, "window workspace label")
        check(NiriService.computeLayout(1, NiriService.windows).W === 800, "workspace layout")
        NiriService.handle({
            WindowFocusChanged: {
                id: null
            }
        })
        check(NiriService.windowTitle === "", "null focus clears title")
        WorkspaceController.fire("move", {
            ws: null,
            from: null
        })
        check(WorkspaceController.hudWs === -1 && WorkspaceController.hudFrom === -1, "null workspace IDs normalized")
        NiriService.handle({
            WindowFocusChanged: {
                id: 10
            }
        })
    }

    // ---- island state ----
    // Each scenario sets the controller's facts directly, so the result does not
    // depend on what is playing, focused or recording on the machine running it.
    function facts(over) {
        return Object.assign({
            address: false,
            media: false,
            recording: false,
            recSecs: -1,
            recStarting: false
        }, over || {})
    }
    function setFacts(over) {
        presentation.facts = facts(over)
    }
    function expectIsland(base, shown, mediaChip, recordingChip, what) {
        check(presentation.baseMode === base, what + ": base " + base + " (got " + presentation.baseMode + ")")
        check(presentation.islandMode === shown, what + ": shows " + shown + " (got " + presentation.islandMode + ")")
        check(presentation.mediaChip === mediaChip, what + ": media chip " + (mediaChip ? "shown" : "hidden"))
        check(presentation.recordingChip === recordingChip, what + ": recording chip " + (recordingChip ? "shown" : "hidden"))
    }
    function baseChecks() {
        setFacts({})
        expectIsland("clock", "clock", false, false, "idle")
        check(island.implicitWidth === Theme.pxEven(Theme.islandBaseWidth, island.dpr), "clock has stable base width")
        setFacts({ address: true })
        expectIsland("address", "address", false, false, "Helium focused")
        setFacts({ address: true, media: true })
        expectIsland("address", "address", true, false, "Helium over media")
        setFacts({ media: true })
        expectIsland("media", "media", false, false, "Helium loses focus to media")
        setFacts({})
        expectIsland("clock", "clock", false, false, "media ends")
        setFacts({ recStarting: true, address: true, media: true })
        expectIsland("recording", "recording", true, false, "recording setup outranks Helium")
        setFacts({ media: true, recording: true, recSecs: 4 })
        expectIsland("recording", "recording", true, false, "fresh recording outranks media")
        setFacts({ media: true, recording: true, recSecs: 5 })
        expectIsland("media", "media", false, true, "recording drops below media at 5 s")
        setFacts({ address: true, recording: true, recSecs: 2 })
        expectIsland("address", "address", false, true, "Helium outranks fresh recording")
        setFacts({ address: true, media: true, recording: true, recSecs: 30 })
        expectIsland("address", "address", true, true, "both chips beside Helium")
        setFacts({ address: true, media: true, mediaFocus: true })
        expectIsland("media", "media", false, false, "open player merges the media chip back into the island")
        setFacts({ mediaFocus: true, recStarting: true })
        expectIsland("media", "media", false, false, "open player keeps the island during recording setup")
        setFacts({ recording: true, recSecs: 30 })
        expectIsland("recording", "recording", false, false, "lone recording keeps the island")
        setFacts({})
    }
    // Interrupts: alert > voice > controller prompt > base, whatever order they
    // arrive in; each one ending reveals whatever is pending under it.
    function alertStart() {
        setFacts({})
        IslandController.showVolume()
        check(presentation.islandMode === "volume", "volume alert route")
        IslandController.showBluetooth({
            name: "Test"
        }, false)
        check(!IslandController.btUp && presentation.islandMode === "bluetooth", "latest alert replaces the previous one")
        IslandController.showGamepadPrompt()
        check(presentation.islandMode === "bluetooth", "prompt after an alert waits behind it")
        setFacts({ address: true })
        check(presentation.islandMode === "bluetooth", "alert holds the island while the base changes")
    }
    function alertExpired() {
        check(presentation.islandMode === "gamepad", "expired alert reveals the pending prompt")
        IslandController.dismissGamepadPrompt()
        check(presentation.islandMode === "address", "dismissed prompt reveals the current base, not the old one")
        IslandController.showGamepadPrompt()
        IslandController.showVolume()
        check(presentation.islandMode === "volume", "alert after a prompt covers it")
        IslandController.voiceSay("hello")
        check(presentation.islandMode === "volume", "voice waits behind an alert")
    }
    function voiceRevealed() {
        check(presentation.islandMode === "voice", "expired alert reveals voice over the prompt")
        setFacts({ media: true })
        check(presentation.islandMode === "voice", "voice holds the island while the base changes")
        IslandController.voiceSayEnd()
        check(presentation.islandMode === "gamepad", "voice ending reveals the pending prompt")
        IslandController.dismissGamepadPrompt()
        check(presentation.islandMode === "media", "dismissed prompt reveals the current base")
        setFacts({})
        check(presentation.islandMode === "clock", "base follows facts with nothing pending")
    }

    // Runs each step, then waits its `wait` (ms) before the next one.
    readonly property var steps: [
        // Settles the island on the clock (its width animates) before baseChecks.
        { run: () => { NiriService.live = false; setFacts({}) }, wait: 600 },
        { run: niriChecks, wait: 0 },
        { run: menuChecks, wait: 0 },
        { run: workspaceChecks, wait: 0 },    // replaces NiriService.windows
        { run: batteryChecks, wait: 0 },
        { run: synergyChecks, wait: 0 },
        { run: socketStart, wait: 400 },
        { run: socketChecks, wait: 400 },
        { run: socketReplies, wait: 400 },
        { run: socketGone, wait: 0 },
        { run: displaySetup, wait: 200 },
        { run: displayChecks, wait: 0 },
        { run: baseChecks, wait: 0 },
        { run: alertStart, wait: 2600 },    // alerts time out after 2.2 s
        { run: alertExpired, wait: 2600 },
        { run: voiceRevealed, wait: 0 }
    ]
    property int step: 0
    property int assertions: 0
    function check(condition, message) {
        if (!condition)
            throw new Error("FAIL: " + message)
        assertions++
    }
    function select(mode) {
        OverlayController.launcherMode = mode
        check(menu.page !== null, mode + " loads")
        menu.page.query = ""
        menu.page.refresh()
        check(menu.page.contentWidth > 0 && menu.page.contentHeight > 0, mode + " geometry")
    }
    Timer {
        id: runner
        interval: 1
        running: true
        onTriggered: {
            try {
                if (test.step >= test.steps.length) {
                    console.log("SMOKE PASS: " + test.assertions + " assertions")
                    Qt.quit()
                    return
                }
                const s = test.steps[test.step++]
                s.run()
                interval = Math.max(1, s.wait)
                restart()
            } catch (error) {
                console.error(error)
                Qt.quit()
            }
        }
    }
}
