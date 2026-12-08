pragma Singleton
import QtQuick
import Quickshell

// Shared state between the bar and the shell's lock screen (lock/ShellLock.qml): where each
// bar's island is, so the lock screen can draw its copy exactly there, and whether the bar
// hides its own island while that copy stands in for it.
Singleton {
    id: root

    // The bar's island is hidden while the lock screen (or the unlock handoff) shows its copy.
    property bool barIslandHidden: false
    // Screen name -> the bar's IslandGroup.
    property var islands: ({})

    function registerIsland(name: string, item: var): void {
        const map = Object.assign({}, islands);
        if (item)
            map[name] = item;
        else
            delete map[name];
        islands = map;
    }

    // Where the bar's island group is on screen `name`, in surface coordinates (the bar and
    // the lock surface both start at the output's top-left corner), and how it is scaled.
    function placement(name: string): var {
        const group = islands[name];
        if (!group || !group.parent)
            return null;
        const at = group.parent.mapToItem(null, group.x, 0);
        return { x: at.x, y: at.y, c: group.c, dpr: group.dpr, width: group.width };
    }
}
