pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import ".."

Singleton {
    id: root
    // ---- launcher ----
    property bool launcherOpen: false
    property bool launcherBusy: false   // true while the launcher pill is open or still shrinking back
    property bool launcherMapped: false // the menu surface is still on screen (it unmaps after the hand-off)
    property string launcherScreen: ""
    property var islandWidths: ({})          // per-screen, keyed by output name
    function setIslandWidth(name, w) {
        islandWidths = Object.assign({}, islandWidths, {
                                         [name]: w
                                     })
    }
    // Horizontal offset of the island's centre from the output's centre (the island and
    // its chips are centred as a group, see Bar.qml), per screen.
    property var islandOffsets: ({})
    function setIslandOffset(name, x) {
        if (islandOffsets[name] === x)
            return
        islandOffsets = Object.assign({}, islandOffsets, {
                                          [name]: x
                                      })
    }
    // The open menu pill's horizontal extent on launcherScreen, relative to the
    // output's centre, while it is on screen (chips beside the island move out of
    // its way). Zero width when there is none.
    property real menuLeft: 0
    property real menuRight: 0
    readonly property real islandWidth: islandWidths[launcherScreen] !== undefined ? islandWidths[launcherScreen] : 300
    // The media player opened on hover: it leaves the keyboard alone and closes when
    // the pointer leaves it.
    property bool launcherHover: false
    // The island shows the media while the player is open (or about to open), even
    // when the address bar has it or the media has gone idle. A collapsed media chip
    // then merges back into the island first, and the player expands from there.
    property bool mediaFocus: false
    property string mediaScreen: ""
    property bool mediaHover: false
    function openMedia(screen, hover) {
        if (!MediaService.player)
            return
        if (launcherOpen && launcherMode === "media") {
            if (hover)
                return
            if (launcherHover) {       // pressed while hover-opened: take the keyboard
                launcherHover = false
                return
            }
            launcherOpen = false
            return
        }
        if (mediaMerge.running) {      // already merging; a key press keeps it open
            if (!hover)
                mediaHover = false
            return
        }
        if (launcherOpen)
            launcherOpen = false
        dismissHud()
        mediaScreen = screen
        mediaHover = hover
        const merge = FullscreenBar.bars[screen]?.islandState.islandMode !== "media"
        mediaFocus = true
        if (merge)
            mediaMerge.restart()
        else
            showMedia()
    }
    function showMedia() {
        launcherScreen = mediaScreen
        launcherHover = mediaHover
        launcherMode = "media"
        resetStages()
        launcherOpen = true
    }
    // The island's morph into the media view (and the chip's merge) takes 420 ms.
    Timer {
        id: mediaMerge
        interval: 460
        onTriggered: root.showMedia()
    }
    // Back to the usual base once the player has collapsed into the island again.
    onLauncherMappedChanged: if (!launcherMapped && !launcherOpen && !mediaMerge.running)
        mediaFocus = false
    function toggleMedia() {
        focusedForMedia.running = true
    }
    Process {
        id: focusedForMedia
        command: ["niri", "msg", "--json", "focused-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                let name = root.launcherScreen
                try {
                    name = JSON.parse(text).name
                } catch (e) {}
                root.openMedia(name, false)
            }
        }
    }
    property string launcherMode: "apps"      // a MenuWindow.pages key: "apps" | "hyprbeam" | "windows" | …
    property string pendingMode: "apps"
    Process {
        id: focusedOut
        command: ["niri", "msg", "--json", "focused-output"]
        stdout: StdioCollector {
            onStreamFinished: {
                let name = root.launcherScreen
                try {
                    name = JSON.parse(text).name
                } catch (e) {}
                root.showLauncher(root.pendingMode, name)
            }
        }
    }
    signal dismissHud
    function showLauncher(mode, output) {
        mediaMerge.stop()
        launcherScreen = output
        launcherHover = false
        mediaFocus = false
        launcherMode = mode
        resetStages()
        if (mode === "windows")
            NiriService.refreshTabs()
        launcherOpen = true
    }
    function openLauncher(mode, output) {
        if (launcherOpen && launcherMode === mode && (!output || launcherScreen === output)) {
            launcherOpen = false
            return
        }
        dismissHud()
        if (mode === "hyprbeam")
            HyprbeamService.warm()   // spawns the bridge while niri reports the output
        if (output || launcherOpen) { // explicit target, or switch mode in place
            showLauncher(mode, output || launcherScreen)
            return
        }
        pendingMode = mode
        focusedOut.running = true
    }
    function toggleLauncher() {
        openLauncher("apps")
    }

    function resetStages() {
        CaptureService.captureStage = "scope"
        DisplayService.displayStage = "main"
        SessionService.sessionStage = "main"
        WifiService.wifiStage = "list"
    }
    function syncMenus() {
        WifiService.wifiOpen = launcherOpen && launcherMode === "wifi"
        AudioMenuService.open = launcherOpen && launcherMode === "audio"
        if (!launcherOpen)
            DisplayService.newDisplayName = ""
    }
    onLauncherOpenChanged: syncMenus()
    onLauncherModeChanged: syncMenus()
}
