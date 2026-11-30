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
    // Where the menu grows from, when not the island: {offset, width} relative to the
    // output's centre (the collapsed media chip), and whether it opened on hover (it
    // then leaves the keyboard alone and closes when the pointer leaves it).
    property var launcherOrigin: null
    property bool launcherHover: false
    // The collapsed media chip, per screen ({offset, width}), while it is shown.
    property var mediaChips: ({})
    function setMediaChip(name, geom) {
        mediaChips = Object.assign({}, mediaChips, {
                                       [name]: geom
                                   })
    }
    // The expanded media player: from the media chip if it is shown, else the island.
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
        if (launcherOpen)
            launcherOpen = false
        dismissHud()
        launcherScreen = screen
        launcherOrigin = IslandController.mediaChip && mediaChips[screen] ? mediaChips[screen] : null
        launcherHover = hover
        launcherMode = "media"
        resetStages()
        launcherOpen = true
    }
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
                try {
                    root.launcherScreen = JSON.parse(text).name
                } catch (e) {}
                root.launcherOrigin = null
                root.launcherHover = false
                root.launcherMode = root.pendingMode
                root.resetStages()
                if (root.pendingMode === "windows")
                    NiriService.refreshTabs()
                root.launcherOpen = true
            }
        }
    }
    signal dismissHud
    function openLauncher(mode) {
        if (launcherOpen && launcherMode === mode) {
            launcherOpen = false
            return
        }
        dismissHud()
        if (mode === "hyprbeam")
            HyprbeamService.warm()   // spawns the bridge while niri reports the output
        if (launcherOpen) {            // switch mode in place
            launcherOrigin = null
            launcherHover = false
            launcherMode = mode
            resetStages()
            if (mode === "windows")
                NiriService.refreshTabs()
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
