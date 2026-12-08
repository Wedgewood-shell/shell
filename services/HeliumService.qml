pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Helide's address bar over its own socket (see helide docs/address-bar-ipc.md): the
// built-in Synergy provider of address.v1 (see core/Synergy.qml for the interface).
// Follows every window's page state and runs completions. It also stands in for the
// browser's own (auto-hidden) address bar: Helide asks for the editor on Ctrl+L or a
// new tab, and is told while the editor is open so it keeps its own bar hidden.
Singleton {
    id: root

    readonly property string providerId: "helide"
    readonly property string name: "Helide"
    readonly property string appId: "helide"
    // QS_HELIDE_SOCKET overrides the path (the test harness points it nowhere, so a
    // test instance never takes the address bar over from the running shell).
    readonly property string socketPath: Quickshell.env("QS_HELIDE_SOCKET") || ((Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/helide-address-bar.sock")
    property var windows: ({})                  // window id -> latest state event
    property int lastFocusedId: 0               // last window that reported focus
    readonly property bool connected: sock.connected
    readonly property int focusedId: {
        for (const id in windows)
            if (windows[id].focused)
                return windows[id].window || Number(id)
        return 0
    }
    readonly property int lastId: lastFocusedId

    signal editorRequested(var window)
    signal suggestionsReady(string requestId, var items)

    // The window the shell's editor is open for (0 = closed); resent on reconnect.
    property int editorWindow: 0
    function setEditorOpen(window, open) {
        editorWindow = open ? window : 0
        send({
                 "cmd": "address_bar_open",
                 "open": open,
                 "window": window
             })
    }

    function send(obj) {
        if (!sock.connected)
            return
        sock.write(JSON.stringify(obj) + "\n")
        sock.flush()
    }
    function navigate(window, text) {
        send({
                 "cmd": "navigate",
                 "text": text,
                 "window": window
             })
    }
    function newTab(window) {
        send({
                 "cmd": "new_tab",
                 "window": window
             })
    }
    function closeTab(window) {
        send({
                 "cmd": "close_tab",
                 "window": window
             })
    }
    function complete(window, requestId, text) {
        send({
                 "id": requestId,
                 "cmd": "complete",
                 "text": text,
                 "window": window
             })
    }

    function handle(msg) {
        if (msg.event === "focus_address_bar") {
            // Helium would have focused its hidden address bar ("shortcut" for
            // Ctrl+L, "new_tab"): open ours for that window instead.
            const next = Object.assign({}, windows)
            next[msg.window] = Object.assign({}, msg, {
                                                 "event": "state"
                                             })
            windows = next
            lastFocusedId = msg.window
            editorRequested(msg.window)
        } else if (msg.event === "state") {
            const next = Object.assign({}, windows)
            next[msg.window] = msg
            windows = next
            if (msg.focused)
                lastFocusedId = msg.window
        } else if (msg.event === "closed") {
            const next = Object.assign({}, windows)
            delete next[msg.window]
            windows = next
            if (lastFocusedId === msg.window)
                lastFocusedId = 0
        } else if (msg.event === "suggestions" && msg.source === "query") {
            suggestionsReady(msg.id, msg.suggestions || [])
        } else if (msg.ok && msg.windows) {
            const next = {}
            for (const w of msg.windows)
                next[w.window] = w
            windows = next
        }
    }

    Socket {
        id: sock
        path: root.socketPath
        connected: true
        onConnectedChanged: {
            if (connected) {
                root.send({
                              "cmd": "subscribe"
                          })
                root.send({
                              "cmd": "register_address_bar"
                          })
                if (root.editorWindow)
                    root.setEditorOpen(root.editorWindow, true)
            } else {
                root.windows = ({})
            }
        }
        parser: SplitParser {
            onRead: line => {
                try {
                    root.handle(JSON.parse(line))
                } catch (e) {}
            }
        }
    }
    // The socket appears and disappears with Helium's Synergy mode; keep retrying.
    Timer {
        interval: 3000
        running: !sock.connected
        repeat: true
        onTriggered: {
            sock.connected = false
            sock.connected = true
        }
    }
}
