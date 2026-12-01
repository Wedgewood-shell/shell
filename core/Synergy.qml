pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Synergy: apps that offer capabilities to the shell. The shell owns all UI,
// animation, keyboard focus and priority; providers only supply data and carry out
// named actions. One capability so far:
//
// address.v1 — a browser-like address bar the island shows and edits. A provider
// is any object with:
//   providerId: string               unique ("helide", "socket:1")
//   name: string                     app name, for display
//   connected: bool
//   windows: { [window id]: { url, title, loading, progress, tab } }
//   focusedId                        the window with focus, 0 when none
//   lastId                           the window that last had focus, 0 when none
//   signal editorRequested(window)   the app wants the shell's editor (Ctrl+L, new tab)
//   signal suggestionsReady(requestId, items)
//   navigate(window, text), complete(window, requestId, text),
//   newTab(window), closeTab(window), setEditorOpen(window, open)
// Built in: HeliumService (Helide's own socket). Other apps connect to `socketPath`
// (SynergyConnection.qml has the wire protocol). Tests register objects directly.
//
// The island follows the provider whose window has focus (else the last one). The
// editor is bound to the provider and window it opened for: it keeps sending there
// while it has the keyboard, and closes when that window, its tab or its provider
// goes away. It is never retargeted to another app.
Singleton {
    id: root

    property var providers: []
    property var links: ({})    // providerId -> disconnect function
    function register(p) {
        if (providers.indexOf(p) >= 0)
            return
        const onRequest = w => root.editorRequestedBy(p, w)
        const onSuggestions = (id, items) => root.suggestionsFrom(p, id, items)
        const onWindows = () => root.windowsChangedFor(p)
        const onConnected = () => {
            if (!p.connected)
                root.lost(p)
        }
        p.editorRequested.connect(onRequest)
        p.suggestionsReady.connect(onSuggestions)
        p.windowsChanged.connect(onWindows)
        // (A socket provider has no connectedChanged signal; it unregisters itself
        // when its connection drops.)
        if (p.connectedChanged)
            p.connectedChanged.connect(onConnected)
        links[p.providerId] = () => {
            p.editorRequested.disconnect(onRequest)
            p.suggestionsReady.disconnect(onSuggestions)
            p.windowsChanged.disconnect(onWindows)
            if (p.connectedChanged)
                p.connectedChanged.disconnect(onConnected)
        }
        providers = providers.concat([p])
    }
    function unregister(p) {
        const i = providers.indexOf(p)
        if (i < 0)
            return
        const unlink = links[p.providerId]
        if (unlink)
            unlink()
        delete links[p.providerId]
        const next = providers.slice()
        next.splice(i, 1)
        providers = next
        lost(p)
        if (lastProvider === p)
            lastProvider = null
    }
    Component.onCompleted: register(HeliumService)

    // Apps connect here (one SynergyConnection each). QS_SYNERGY_SOCKET overrides the
    // path (the test harness uses its own).
    readonly property string socketPath: Quickshell.env("QS_SYNERGY_SOCKET") || ((Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/quickshell-synergy.sock")
    property int connections: 0
    function nextConnectionId() {
        return ++connections
    }
    SocketServer {
        active: true
        path: root.socketPath
        handler: Component {
            SynergyConnection {}
        }
    }

    // ---- what the island shows ----
    readonly property var focusedProvider: providers.find(p => p.connected && p.focusedId) || null
    property var lastProvider: null
    onFocusedProviderChanged: if (focusedProvider)
        lastProvider = focusedProvider
    readonly property var currentProvider: focusedProvider || (lastProvider && lastProvider.connected ? lastProvider : null)
    readonly property var currentWindow: currentProvider ? (currentProvider.focusedId || currentProvider.lastId) : 0
    readonly property var current: currentProvider && currentWindow ? currentProvider.windows[currentWindow] || null : null
    // A window of an address provider has focus.
    readonly property bool active: focusedProvider !== null
    readonly property bool hasTarget: current !== null
    readonly property string url: current ? current.url || "" : ""
    readonly property string title: current ? current.title || "" : ""
    readonly property var focusedState: focusedProvider ? focusedProvider.windows[focusedProvider.focusedId] || null : null
    readonly property bool loading: focusedState ? !!focusedState.loading : false
    readonly property real progress: focusedState ? focusedState.progress || 0 : 0

    // ---- the address editor ----
    readonly property bool editorOpen: OverlayController.launcherOpen && OverlayController.launcherMode === "address"
    property var editorProvider: null
    property var editorWindow: 0
    property var editorTab: undefined
    readonly property var editorState: editorProvider && editorWindow ? editorProvider.windows[editorWindow] || null : null
    readonly property string editorUrl: editorState ? editorState.url || "" : ""
    // The editor should start over for the target's current tab (a new tab asked
    // for it while it was open).
    signal editorRestart

    function setTarget(p, w) {
        if (editorProvider && editorProvider !== p && editorOpen)
            editorProvider.setEditorOpen(editorWindow, false)
        editorProvider = p
        editorWindow = w
        const st = p.windows[w]
        editorTab = st ? st.tab : undefined
        suggestions = []
        completeSeq++
        if (editorOpen)
            p.setEditorOpen(w, true)
    }
    function clearTarget() {
        editorProvider = null
        editorWindow = 0
        editorTab = undefined
        suggestions = []
    }
    // Ctrl+L / a click on the address bar: edit the current window's address. Again
    // (open): close. Returns false when no provider window is focused or open.
    function toggleEditor() {
        if (editorOpen) {
            OverlayController.launcherOpen = false
            return true
        }
        if (!active)
            return false
        setTarget(focusedProvider, focusedProvider.focusedId)
        OverlayController.openLauncher("address")
        return true
    }
    function openEditor() {
        if (!editorOpen && currentProvider) {
            setTarget(currentProvider, currentWindow)
            OverlayController.openLauncher("address")
        }
    }
    onEditorOpenChanged: {
        if (!editorProvider) {
            if (editorOpen && currentProvider)
                setTarget(currentProvider, currentWindow)
            return
        }
        editorProvider.setEditorOpen(editorWindow, editorOpen)
        if (!editorOpen)
            tabChanged.stop()
    }
    function closeEditor() {
        if (editorOpen)
            OverlayController.launcherOpen = false
    }

    function editorRequestedBy(p, w) {
        tabChanged.stop()
        if (editorOpen && editorProvider === p && editorWindow === w) {
            editorRestart()
            return
        }
        setTarget(p, w)
        if (editorOpen)
            editorRestart()
        else
            OverlayController.openLauncher("address")
    }
    function windowsChangedFor(p) {
        if (p !== editorProvider || !editorOpen)
            return
        const st = p.windows[editorWindow]
        if (!st) {
            closeEditor()
            return
        }
        // Another tab became the window's current one (a scrub, a browser shortcut):
        // the editor shows the old tab's address, so close it, giving the keyboard back
        // to the page. Waits briefly in case it is a new tab asking for the editor.
        if (st.tab !== undefined && editorTab !== undefined && st.tab !== editorTab)
            tabChanged.restart()
        editorTab = st.tab
    }
    Timer {
        id: tabChanged
        interval: 150
        onTriggered: root.closeEditor()
    }
    function lost(p) {
        if (p !== editorProvider)
            return
        closeEditor()
        clearTarget()
    }

    // Completions for the editor: only the latest request's reply, from its provider.
    property var suggestions: []
    property int completeSeq: 0
    function complete(text) {
        completeSeq++
        if (!editorProvider || text.trim() === "") {
            suggestions = []
            return
        }
        editorProvider.complete(editorWindow, "c" + completeSeq, text)
    }
    function suggestionsFrom(p, id, items) {
        if (p === editorProvider && id === "c" + completeSeq)
            suggestions = items || []
    }
    function navigate(text) {
        if (editorProvider)
            editorProvider.navigate(editorWindow, text)
    }
    function newTab() {
        if (editorProvider)
            editorProvider.newTab(editorWindow)
    }
    function closeTab() {
        if (editorProvider)
            editorProvider.closeTab(editorWindow)
    }
}
