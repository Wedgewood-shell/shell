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
//   appId: string                     niri app id, for per-output window matching
//   windows: { [window id]: { url, title, loading, progress, tab } }
//   focusedId                        the window with focus, 0 when none
//   signal editorRequested(window)   the app wants the shell's editor (Ctrl+L, new tab)
//   signal suggestionsReady(requestId, items)
//   navigate(window, text), complete(window, requestId, text),
//   newTab(window), closeTab(window), setEditorOpen(window, open)
// Built in: HeliumService (Helide's own socket). Other apps connect to `socketPath`
// (SynergyConnection.qml has the wire protocol). Tests register objects directly.
//
// Each island follows its output's active window. The editor is bound to the
// provider and window it opened for: it keeps sending there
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

    // ---- what each island shows ----
    readonly property var focusedProvider: providers.find(p => p.connected && p.focusedId && p.appId && p.appId === NiriService.focusedAppId)
        || providers.find(p => p.connected && p.focusedId && !p.appId) || null

    // Synergy IDs and niri IDs are different. Learn pairs when both sides agree
    // on focus; keep those pairs when a window moves or loses keyboard focus.
    property var windowLinks: ({}) // providerId -> { niri ID: provider window ID }
    readonly property string focusPair: focusedProvider?.appId && focusedProvider.appId === NiriService.focusedAppId
        ? JSON.stringify([focusedProvider.providerId, focusedProvider.focusedId, NiriService.focusedWindowId]) : ""
    onFocusPairChanged: {
        // The two streams may report the same focus change in either order.
        if (focusPair)
            settleFocus.restart()
        else
            settleFocus.stop()
    }
    Timer {
        id: settleFocus
        interval: 100
        onTriggered: root.rememberFocus()
    }
    function knownWindows(p) {
        const known = {}
        for (const [id, w] of Object.entries(windowLinks[p.providerId] || {})) {
            if (NiriService.windows[id]?.app_id === p.appId && p.windows[w])
                known[id] = w
        }
        return known
    }
    function rememberFocus() {
        const p = focusedProvider, id = NiriService.focusedWindowId
        if (!focusPair || id === null || !p.windows[p.focusedId])
            return
        const known = knownWindows(p)
        // A conflicting claim is usually the other stream catching up.
        if (known[id] !== undefined || Object.values(known).includes(p.focusedId))
            return
        known[id] = p.focusedId
        windowLinks = Object.assign({}, windowLinks, { [p.providerId]: known })
    }
    function forgetWindows(p) {
        if (!(p.providerId in windowLinks))
            return
        const next = Object.assign({}, windowLinks)
        delete next[p.providerId]
        windowLinks = next
    }
    function target(p, w) {
        const state = p?.connected && p.windows[w]
        return state ? { provider: p, window: w, state: state } : null
    }
    function windowMatches(p) {
        const matched = knownWindows(p)
        // A single unmatched window on each side can be identified even on
        // startup with another display focused. Never guess among several.
        const unmatched = Object.values(NiriService.windows).filter(w => w.app_id === p.appId && matched[w.id] === undefined)
        const used = Object.values(matched).map(String)
        const remaining = Object.keys(p.windows).filter(w => !used.includes(w))
        if (unmatched.length === 1 && remaining.length === 1
            && !providers.some(other => other !== p && other.connected && other.appId === p.appId))
            matched[unmatched[0].id] = p.windows[remaining[0]].id ?? p.windows[remaining[0]].window ?? remaining[0]
        return matched
    }
    function addressFor(output) {
        if (!output)
            return null
        const win = NiriService.activeWindow(output)
        if (!win)
            return null
        for (const p of providers) {
            if (p.connected && p.appId && p.appId === win.app_id) {
                const matched = target(p, windowMatches(p)[win.id])
                if (matched)
                    return matched
            }
        }
        // Older socket clients without an app ID can only report global focus.
        return win.is_focused && focusedProvider && !focusedProvider.appId
            ? target(focusedProvider, focusedProvider.focusedId) : null
    }
    function outputFor(p, w) {
        if (p.appId) {
            const match = Object.entries(windowMatches(p)).find(([id, window]) => window === w)
            if (match)
                return NiriService.workspaces[NiriService.windows[match[0]]?.workspace_id]?.output || ""
        }
        return p.focusedId === w && (!p.appId || p.appId === NiriService.focusedAppId) ? NiriService.focusedOutput : ""
    }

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
        if (editorProvider && (editorProvider !== p || editorWindow !== w) && editorOpen)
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
        const output = NiriService.focusedOutput
        const address = addressFor(output)
        return openEditor(address || (focusedProvider && target(focusedProvider, focusedProvider.focusedId)), output)
    }
    function openEditor(address, output) {
        if (editorOpen || !address || !output)
            return false
        setTarget(address.provider, address.window)
        OverlayController.openLauncher("address", output)
        return true
    }
    onEditorOpenChanged: {
        if (!editorProvider)
            return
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
        const output = outputFor(p, w)
        if (!output)
            return
        if (editorOpen) {
            if (OverlayController.launcherScreen !== output)
                closeEditor()
            else {
                setTarget(p, w)
                editorRestart()
                return
            }
        }
        openEditor(target(p, w), output)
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
        forgetWindows(p)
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
