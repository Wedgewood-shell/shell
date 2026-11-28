pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

Singleton {
    id: root
    // Both surfaces follow the same animated offset on each output.
    property var bars: ({})

    function coversBar(output, width, height) {
        if (!Settings.revealBarInFullscreen || NiriService.overviewOpen)
            return false
        const ws = NiriService.wsOnOutput(output).find(w => w.is_active)
        const win = NiriService.windows[ws?.active_window_id]
        // Niri's IPC doesn't report fullscreen. Check the active workspace's
        // window against the foreign-toplevel state as well as its geometry,
        // so our full-width tiling mode isn't mistaken for true fullscreen.
        if (BarMode.spanKind(win, width, height) !== "smart")
            return false
        return ToplevelManager.toplevels.values.some(t => t.fullscreen
                    && t.appId === (win.app_id ?? "") && t.title === (win.title ?? "")
                    && t.screens.some(s => s.name === output))
    }

    function setBar(output, bar) {
        const next = Object.assign({}, bars)
        if (bar)
            next[output] = bar
        else
            delete next[output]
        bars = next
    }
}
