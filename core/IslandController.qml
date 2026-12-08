pragma Singleton
import QtQuick
import Quickshell
import ".."

Singleton {
    id: root
    property string hotEdge: ""
    property int hotEdgePhase: 0
    // Shared interrupt data and timers; IslandState decides where to show them.
    // Short alerts (volume, battery, ...): the latest replaces the previous one and
    // restarts the timeout.
    property string alert: ""
    function show(mode) {
        alert = mode
        islandTimer.restart()
    }
    Timer {
        id: islandTimer
        interval: 2200
        onTriggered: root.alert = ""
    }

    // Voice conversation (ephemeral): what the assistant says / the live
    // transcript of the user's reply. Driven over IPC by ttsd / sttd.
    property bool voiceActive: false
    property string voiceKind: "" // say | listen | final | notice
    property string voiceText: ""
    function voiceShow(kind, text, lingerMs) {
        voiceKind = kind
        voiceText = text
        voiceActive = true
        voiceTimer.interval = lingerMs
        voiceTimer.restart()
    }
    function voiceEnd() {
        voiceTimer.stop()
        voiceActive = false
        voiceText = ""
    }
    // Failsafe so a lost "speech ended" message can't pin the island.
    Timer {
        id: voiceTimer
        onTriggered: root.voiceEnd()
    }
    function voiceSay(text) {
        voiceShow("say", text, 120000)
    }
    function voiceSayEnd() {
        if (voiceKind === "say")
            voiceEnd()
    }
    function voiceListen() {
        voiceShow("listen", "", 150000)
    }
    function voicePartial(text) {
        if (voiceKind === "listen")
            voiceText = text.trim()
    }
    // status: ok | nopi | "" (empty text = nothing heard)
    function voiceFinal(text, status) {
        if (!text.trim())
            voiceShow("notice", "Didn't catch that", 1800)
        else if (status === "nopi")
            voiceShow("notice", "No pi session to reply to", 2500)
        else
            voiceShow("final", text.trim(), 2200)
    }
    function showVolume() {
        show("volume")
    }

    property var btDevice: null
    property bool btUp: true
    function showBluetooth(dev, up) {
        btDevice = dev
        btUp = up !== false
        show("bluetooth")
    }
    function showBattery() {
        show("battery")
    }
    function showBrightness() {
        show("brightness")
    }
    function showNetwork() {
        show("network")
    }

    // Controller prompt (until answered or timed out): a Bluetooth controller
    // connected, so offer to launch Niriplay. Driven by the controller itself through
    // GamepadService: left/right move the highlight, A picks, B dismisses.
    property bool gamepadPrompt: false
    property int gamepadChoice: 0 // 0 yes, 1 no
    Timer {
        id: gamepadTimer
        interval: 10000
        onTriggered: root.dismissGamepadPrompt()
    }
    function showGamepadPrompt() {
        gamepadPrompt = true
        gamepadChoice = 0
        gamepadTimer.restart()
    }
    function dismissGamepadPrompt() {
        if (!gamepadPrompt)
            return
        gamepadPrompt = false
        gamepadTimer.stop()
    }
    function gamepadAction(name) {
        if (!gamepadPrompt)
            return
        if (name === "left" || name === "right") {
            gamepadChoice = name === "left" ? 0 : 1
            gamepadTimer.restart()
        } else if (name === "confirm") {
            if (gamepadChoice === 0)
                Quickshell.execDetached(["/usr/bin/niriplay"])
            dismissGamepadPrompt()
        } else if (name === "back") {
            dismissGamepadPrompt()
        }
    }
}
