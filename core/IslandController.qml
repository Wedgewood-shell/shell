pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Singleton {
    id: root
    property string hotEdge: ""
    property int hotEdgePhase: 0
    // Base state: persists while its condition holds ("clock" is the default;
    // other base states override it). Ephemeral states (alerts, menus) are
    // timed / user-driven and fall back to the current base state.
    // Follows Helium: while one of its windows has focus (or the address editor
    // that took its focus is open) the island shows the address bar.
    // A menu takes keyboard focus away from Helium, so while one is open (and
    // briefly after, until focus returns) the base stays "helium" if Helium was
    // the base when the menu opened.
    property bool heliumHold: false
    readonly property bool menuUp: OverlayController.launcherOpen
    onMenuUpChanged: {
        if (menuUp) {
            holdRelease.stop()
            heliumHold = heliumHold || HeliumService.active
        } else {
            holdRelease.restart()
        }
    }
    Timer {
        id: holdRelease
        interval: 600
        onTriggered: root.heliumHold = false
    }
    readonly property bool heliumBase: HeliumService.active || (OverlayController.launcherOpen && OverlayController.launcherMode === "address") || (heliumHold && HeliumService.lastFocusedId !== 0)
    // Priority: recording setup > Helium > fresh recording (first 5 s) > media (MPRIS)
    // > recording > clock. A base that loses to a higher one is shown collapsed beside
    // the island (bar/MediaChip.qml, bar/RecordingChip.qml).
    //
    // Every input to the base state, gathered in one object. The policy below reads
    // only these facts, never a service; tests replace the binding with fixed facts.
    property var facts: ({
            "helium": heliumBase,
            "media": MediaService.active,
            "recording": CaptureService.recording,
            "recSecs": CaptureService.recSecs,
            "recStarting": CaptureService.starting
        })
    readonly property bool recFresh: facts.recording && facts.recSecs < 5
    readonly property string baseMode: {
        if (facts.recStarting)
            return "recording"
        if (facts.helium)
            return "helium"
        if (recFresh)
            return "recording"
        if (facts.media)
            return "media"
        return facts.recording ? "recording" : "clock"
    }
    readonly property bool mediaChip: facts.media && baseMode !== "media"
    readonly property bool recordingChip: facts.recording && baseMode !== "recording"
    property string islandMode: baseMode
    // When the island shows something other than the clock as its base,
    // the date/time moves into the bar's right module.
    readonly property bool clockInBar: baseMode !== "clock"
    // The controller prompt outranks the base state (see the gamepad prompt below).
    readonly property string restMode: gamepadPrompt ? "gamepad" : baseMode
    function resting() {
        return voiceActive ? "voice" : (gamepadPrompt ? "gamepad" : baseMode)
    }
    onBaseModeChanged: if (!islandTimer.running) islandMode = resting()
    Timer {
        id: islandTimer
        interval: 2200
        onTriggered: root.islandMode = root.resting()
    }

    // Voice conversation (ephemeral): what the assistant says / the live
    // transcript of the user's reply. Driven over IPC by ttsd / sttd.
    // Short alerts (volume, ...) can interrupt it; it returns afterwards.
    property bool voiceActive: false
    property string voiceKind: "" // say | listen | final | notice
    property string voiceText: ""
    function voiceShow(kind, text, lingerMs) {
        voiceKind = kind
        voiceText = text
        voiceActive = true
        if (!islandTimer.running)
            islandMode = "voice"
        voiceTimer.interval = lingerMs
        voiceTimer.restart()
    }
    function voiceEnd() {
        voiceTimer.stop()
        voiceActive = false
        voiceText = ""
        if (!islandTimer.running)
            islandMode = resting()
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
    function show(mode) {
        islandMode = mode
        islandTimer.restart()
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

    // Controller prompt (persistent until answered or timed out): a Bluetooth controller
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
        islandMode = "gamepad"
    }
    function dismissGamepadPrompt() {
        if (!gamepadPrompt)
            return
        gamepadPrompt = false
        gamepadTimer.stop()
        if (!islandTimer.running)
            islandMode = resting()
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
