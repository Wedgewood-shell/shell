pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import ".."

// The desktop's notification server (org.freedesktop.Notifications), replacing mako.
// Every notification shown gets a row in `popups` (newest first), which
// notifications/NotificationPopups.qml draws. Rows are removed by their card once its
// exit animation has finished, so a notification closed by its app, dismissed or
// timed out always animates out.
Singleton {
    id: root

    // Like mako's ignore-timeout: every notification shows for this long (except
    // critical ones, which stay until dismissed), whatever timeout the app asked for.
    readonly property int defaultTimeout: 5000
    readonly property int maxVisible: 4

    // id -> Notification, for the rows below.
    property var byId: ({})
    readonly property ListModel popups: ListModel {}

    // A notification replaced in place (same id, new content): its card restarts its timer.
    signal refreshed(int nid)

    // Shown elsewhere: bluetooth connect/disconnect toasts go to the island.
    function hidden(n) {
        return n.appName === "blueman" && /^(Connected|Disconnected)/.test(n.body)
    }
    function indexOf(nid) {
        for (let i = 0; i < popups.count; i++)
            if (popups.get(i).nid === nid)
                return i
        return -1
    }
    function notification(nid) {
        return byId[nid] ?? null
    }
    // Called by a card when its exit animation is over.
    function remove(nid) {
        const i = indexOf(nid)
        if (i >= 0)
            popups.remove(i)
        delete byId[nid]
    }

    NotificationServer {
        keepOnReload: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        bodyImagesSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            if (root.hidden(n))
                return
            n.tracked = true
            if (root.indexOf(n.id) >= 0) {
                root.byId[n.id] = n
                root.refreshed(n.id)
                return
            }
            root.byId[n.id] = n
            root.popups.insert(0, {
                "nid": n.id
            })
        }
    }
}
