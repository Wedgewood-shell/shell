import QtQuick
import Quickshell
import ".."

MenuPage {
    id: page
    tiles: true
    title: SessionService.sessionStage === "reboot" ? "Reboot — which kind?" : "Power"
    glyph: Theme.g.power
    Connections {
        target: SessionService
        function onSessionStageChanged() {
            page.refresh()
        }
    }
    function filter(q) {
        if (SessionService.sessionStage === "reboot")
            return [
                        {
                            name: "Restart",
                            label: "Restart",
                            glyph: Theme.g.refresh,
                            tint: Theme.warning,
                            act: "restart"
                        },
                        {
                            name: "Firmware restart",
                            label: "Firmware",
                            glyph: Theme.g.firmware,
                            tint: Theme.purple,
                            act: "firmware"
                        }
                    ]
        return [
                    {
                        name: "Exit",
                        label: "Exit",
                        glyph: Theme.g.logout,
                        tint: Theme.muted,
                        act: "exit"
                    },
                    {
                        name: "Sleep",
                        label: "Sleep",
                        glyph: Theme.g.sleep,
                        tint: Theme.highlight,
                        act: "sleep"
                    },
                    {
                        name: "Lock",
                        label: "Lock",
                        glyph: Theme.g.lock,
                        tint: Theme.text,
                        act: "lock"
                    },
                    {
                        name: "Shutdown",
                        label: "Shutdown",
                        glyph: Theme.g.power,
                        tint: Theme.danger,
                        act: "shutdown"
                    },
                    {
                        name: "Reboot",
                        label: "Reboot",
                        glyph: Theme.g.reboot,
                        tint: Theme.warning,
                        act: "reboot"
                    }
                ]
    }
    function initialIndex() {
        return SessionService.sessionStage === "main" ? 1 : 0
    }
    function activate(item) {
        if (!item)
            return
        if (item.act === "reboot") {
            SessionService.sessionStage = "reboot"
            page.refresh()
            return
        }
        OverlayController.launcherOpen = false
        SessionService.runSession(item.act)
        return
    }
    function handleKey(key) {
        if ((key === Qt.Key_Escape || key === Qt.Key_Backspace) && SessionService.sessionStage !== "main") {
            SessionService.sessionStage = "main"
            return true
        }
        return false
    }
}
