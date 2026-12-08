import QtQuick
import Quickshell
import ".."

// Presentation for one output. The services and interrupt timers are shared,
// but only the focused output shows their status. App state is local even there.
QtObject {
    id: root
    required property string output
    readonly property bool focused: output !== "" && output === (NiriService.focusedOutput || Quickshell.screens[0]?.name)
    readonly property var addressTarget: Synergy.editorOpen && OverlayController.launcherScreen === output && Synergy.editorState
        ? Synergy.target(Synergy.editorProvider, Synergy.editorWindow) : Synergy.addressFor(output)
    readonly property bool loading: !!addressTarget?.state.loading
    readonly property real progress: addressTarget?.state.progress || 0

    // Tests replace this binding with fixed inputs to exercise the priority policy.
    property var facts: ({
        address: addressTarget !== null,
        media: focused && MediaService.active,
        recording: focused && CaptureService.recording,
        recSecs: CaptureService.recSecs,
        recStarting: focused && CaptureService.starting,
        // The expanded player belongs to its own output during the handoff.
        mediaFocus: focused && OverlayController.mediaFocus && OverlayController.mediaScreen === output
    })
    readonly property string baseMode: {
        if (facts.mediaFocus)
            return "media"
        if (facts.recStarting)
            return "recording"
        if (facts.address)
            return "address"
        if (facts.recording && facts.recSecs < 5)
            return "recording"
        if (facts.media)
            return "media"
        return facts.recording ? "recording" : "clock"
    }
    readonly property bool mediaChip: facts.media && baseMode !== "media"
    readonly property bool recordingChip: facts.recording && baseMode !== "recording"
    readonly property bool clockInBar: baseMode !== "clock"

    // Interrupts fall back to whatever is still pending, not the old mode.
    readonly property string islandMode: {
        if (focused) {
            if (IslandController.alert !== "")
                return IslandController.alert
            if (IslandController.voiceActive)
                return "voice"
            if (IslandController.gamepadPrompt)
                return "gamepad"
        }
        return baseMode
    }
}
