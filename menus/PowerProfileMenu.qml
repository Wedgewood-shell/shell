import QtQuick
import Quickshell
import ".."

MenuPage {
    id: page
    tiles: true
    title: "Power profile"
    glyph: Theme.g.bolt

    function filter(q) {
        return [
                    {
                        name: "Performance",
                        label: "Performance",
                        sub: "",
                        glyph: Theme.g.bolt,
                        tint: Theme.warning,
                        profile: "performance"
                    },
                    {
                        name: "Balanced",
                        label: "Balanced",
                        sub: "",
                        glyph: Theme.g.balanced,
                        tint: Theme.highlight,
                        profile: "balanced"
                    },
                    {
                        name: "Power saver",
                        label: "Power saver",
                        sub: "",
                        glyph: Theme.g.saver,
                        tint: Theme.success,
                        profile: "power-saver"
                    }
                ]
    }
    function initialIndex() {
        return Math.max(0, results.findIndex(r => r.profile === SystemService.profile))
    }
    function activate(item) {
        if (!item)
            return
        OverlayController.launcherOpen = false
        SystemService.setProfile(item.profile)
        return
    }
    function handleKey(key) {
        return false
    }
}
