pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth

// Bluetooth game controllers. Quickshell has no gamepad API, so while a controller is
// connected a helper (scripts/gamepad-input.py) streams its joystick events, which are
// mapped to menu actions here. The helper only reads the device, so games still get
// the controller's input.
Singleton {
    id: root

    // Fired when a controller connects (including ones already connected at login,
    // once the shell has settled) and when the last one disconnects.
    signal newPad
    signal padsGone
    // A menu action from the controller: left | right | confirm | back.
    signal action(string name)

    function isPad(d) {
        const i = (d && d.icon || "").toLowerCase()
        return i.indexOf("gaming") >= 0 || i.indexOf("joystick") >= 0
    }

    // address -> connected? for every controller in Bluetooth.devices
    property var padState: ({})
    readonly property bool padConnected: Object.keys(padState).some(k => padState[k])
    function setPad(addr, on) {
        const m = Object.assign({}, padState)
        m[addr] = on
        padState = m
    }
    onPadConnectedChanged: if (!padConnected) padsGone()

    // A controller that is already connected when the shell starts is announced once
    // the Bluetooth stack has settled (same grace period as BluetoothService).
    property bool armed: false
    property bool startupPending: false
    Timer {
        interval: 3000
        running: true
        onTriggered: {
            root.armed = true
            if (root.startupPending && root.padConnected)
                root.newPad()
            root.startupPending = false
        }
    }

    Instantiator {
        model: Bluetooth.devices
        delegate: QtObject {
            id: entry
            required property var modelData
            readonly property string addr: modelData.address
            readonly property bool pad: root.isPad(modelData)
            readonly property bool conn: modelData.connected
            Component.onCompleted: {
                if (!pad)
                    return
                root.setPad(addr, conn)
                if (conn) {
                    if (root.armed)
                        root.newPad()
                    else
                        root.startupPending = true
                }
            }
            onConnChanged: {
                if (!pad)
                    return
                root.setPad(addr, conn)
                if (conn && root.armed)
                    root.newPad()
            }
            Component.onDestruction: if (pad) root.setPad(addr, false)
        }
    }

    // Runs only while a controller is connected; idles at zero cost otherwise.
    Process {
        id: reader
        running: root.padConnected
        command: ["python3", Quickshell.shellDir + "/scripts/gamepad-input.py"]
        stdout: SplitParser {
            onRead: line => root.handle(line)
        }
    }

    // Xbox layout by joystick button index (DualSense Cross/Circle use the same indices).
    readonly property var buttonActions: ({
                                              0: "confirm",   // A
                                              1: "back"       // B
                                          })
    readonly property int stickDeadzone: 16000
    // Left stick X (axis 0) and D-pad X (axis 6). Edge-triggered: one step per push.
    property var axisDir: ({})

    function handle(line) {
        const p = line.trim().split(" ")
        if (p.length < 3)
            return
        const n = parseInt(p[1])
        const v = parseInt(p[2])
        if (p[0] === "button") {
            if (v === 1 && buttonActions[n] !== undefined)
                root.action(buttonActions[n])
        } else if (p[0] === "axis") {
            if (n !== 0 && n !== 6)
                return
            const d = v < -stickDeadzone ? -1 : v > stickDeadzone ? 1 : 0
            const prev = axisDir[n] || 0
            axisDir[n] = d
            if (d !== 0 && d !== prev)
                root.action(d < 0 ? "left" : "right")
        }
    }
}
