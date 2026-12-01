import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// One app connected to the Synergy socket (core/Synergy.qml), speaking JSON lines.
// After a hello offering address.v1 it is registered as an address provider; it is
// dropped again when it disconnects. Protocol 1:
//
// app -> shell
//   {"type":"hello","protocol":1,"app":"Name","app_id":"org.example.App",
//    "capabilities":["address.v1"]}
//       app_id (optional, recommended): the app's niri app id. The shell then only
//       believes the app's focus claims while niri has a window of that app focused.
//   {"type":"windows","windows":[W, ...]}       all windows (replaces the previous set)
//   {"type":"window","window":W}                one window added or changed
//   {"type":"window_closed","id":ID}
//   {"type":"request_editor","window":ID}       open the shell's address editor
//   {"type":"suggestions","request":R,"items":[S, ...]}   reply to "complete"
//   W = {"id":ID,"url":"","title":"","loading":false,"progress":0.0,"tab":ID,"focused":false}
//   S = {"contents":"","description":"","fill":"","type":"","url":"","default":false}
//       type: url-what-you-typed | history-url | bookmark-title | search-suggest | ...
//       (only address types can be inline-completed); fill is what Enter navigates to.
//
// shell -> app
//   {"type":"welcome","protocol":1,"capabilities":["address.v1"]}  (what was accepted)
//   {"type":"editor","window":ID,"open":true}   the editor is open for that window
//   {"type":"complete","request":R,"window":ID,"text":""}
//   {"type":"navigate","window":ID,"text":""}   text: a URL or a search
//   {"type":"new_tab","window":ID} / {"type":"close_tab","window":ID}
//   {"type":"error","error":""}
//
// ID: a number or string chosen by the app. Apps only send data; they cannot send UI,
// run commands or change the island's priorities.
Socket {
    id: conn
    readonly property int protocol: 1
    readonly property var known: ["address.v1"]

    property string providerId: ""
    property string name: ""
    property string appId: ""
    property bool registered: false
    property var windows: ({})
    property var lastId: 0
    readonly property var claimedFocus: {
        for (const k in windows)
            if (windows[k].focused)
                return windows[k].id
        return 0
    }
    readonly property var focusedId: claimedFocus && (appId === "" || NiriService.focusedAppId === appId) ? claimedFocus : 0
    onFocusedIdChanged: if (focusedId)
        lastId = focusedId

    signal editorRequested(var window)
    signal suggestionsReady(string requestId, var items)

    function send(o) {
        if (!connected)
            return
        write(JSON.stringify(o) + "\n")
        flush()
    }
    function error(text) {
        send({
                 "type": "error",
                 "error": text
             })
    }

    // ---- address.v1, shell -> app ----
    function navigate(window, text) {
        send({
                 "type": "navigate",
                 "window": window,
                 "text": text
             })
    }
    function complete(window, requestId, text) {
        send({
                 "type": "complete",
                 "request": requestId,
                 "window": window,
                 "text": text
             })
    }
    function newTab(window) {
        send({
                 "type": "new_tab",
                 "window": window
             })
    }
    function closeTab(window) {
        send({
                 "type": "close_tab",
                 "window": window
             })
    }
    function setEditorOpen(window, open) {
        send({
                 "type": "editor",
                 "window": window,
                 "open": open
             })
    }

    // ---- app -> shell ----
    function str(v, max) {
        return typeof v === "string" ? v.slice(0, max || 2048) : ""
    }
    function isId(v) {
        return (typeof v === "number" && isFinite(v) && v !== 0) || (typeof v === "string" && v !== "" && v.length <= 128)
    }
    function cleanWindow(w) {
        if (!w || !isId(w.id))
            return null
        const p = Number(w.progress)
        return {
            "id": w.id,
            "url": str(w.url),
            "title": str(w.title, 512),
            "loading": !!w.loading,
            "progress": isFinite(p) ? Math.max(0, Math.min(1, p)) : 0,
            "tab": isId(w.tab) ? w.tab : undefined,
            "focused": !!w.focused
        }
    }
    function cleanItem(s) {
        return {
            "contents": str(s && s.contents),
            "description": str(s && s.description, 512),
            "fill": str(s && s.fill),
            "type": str(s && s.type, 64),
            "url": str(s && s.url),
            "default": !!(s && s.default)
        }
    }
    function hello(m) {
        if (registered)
            return error("already registered")
        if (m.protocol !== protocol) {
            error("unsupported protocol (this shell speaks " + protocol + ")")
            connected = false
            return
        }
        const caps = Array.isArray(m.capabilities) ? m.capabilities.filter(c => known.includes(c)) : []
        name = str(m.app, 128) || "app"
        appId = str(m.app_id, 256)
        providerId = "socket:" + Synergy.nextConnectionId() + ":" + name
        send({
                 "type": "welcome",
                 "protocol": protocol,
                 "capabilities": caps
             })
        if (caps.includes("address.v1")) {
            registered = true
            Synergy.register(conn)
        }
    }
    function handle(m) {
        if (!m || typeof m.type !== "string")
            return error("messages need a type")
        if (m.type === "hello")
            return hello(m)
        if (!registered)
            return error("send hello with a supported capability first")
        if (m.type === "windows") {
            const next = {}
            for (const w of (Array.isArray(m.windows) ? m.windows : []).slice(0, 256)) {
                const c = cleanWindow(w)
                if (c)
                    next[c.id] = c
            }
            windows = next
        } else if (m.type === "window") {
            const c = cleanWindow(m.window)
            if (!c)
                return error("window needs an id")
            const next = Object.assign({}, windows)
            next[c.id] = c
            windows = next
        } else if (m.type === "window_closed") {
            const next = Object.assign({}, windows)
            delete next[m.id]
            windows = next
            if (lastId === m.id)
                lastId = 0
        } else if (m.type === "request_editor") {
            if (windows[m.window])
                editorRequested(m.window)
            else
                error("unknown window")
        } else if (m.type === "suggestions") {
            suggestionsReady(str(m.request, 64), (Array.isArray(m.items) ? m.items : []).slice(0, 50).map(cleanItem))
        } else {
            error("unknown type " + str(m.type, 64))
        }
    }
    parser: SplitParser {
        onRead: line => {
            let m = null
            try {
                m = JSON.parse(line)
            } catch (e) {
                conn.error("invalid JSON")
                return
            }
            conn.handle(m)
        }
    }
    function drop() {
        if (!registered)
            return
        registered = false
        Synergy.unregister(conn)
    }
    onConnectedChanged: if (!connected)
        drop()
    Component.onDestruction: drop()
}
