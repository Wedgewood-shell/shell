//@ pragma UseQApplication
import QtQuick
import Quickshell

ShellRoot {
    // Referencing the singleton installs system-event / presentation wiring.
    readonly property var integration: Integration
    readonly property var switcher: SwitcherController
    IpcEndpoints {}
    // The session lock: the island morphs into the unlock dialog and back. Loaded on its own,
    // so that if it can't be (say, Wedgewood Access isn't installed), the rest of the shell
    // still runs and `wedgewood-lock` uses the standalone lock screen.
    property QtObject shellLock: null
    Component.onCompleted: {
        const component = Qt.createComponent(Qt.resolvedUrl("lock/ShellLock.qml"));
        if (component.status === Component.Ready)
            shellLock = component.createObject(this, {});
        else
            console.error("Shell lock unavailable, using the standalone lock screen:", component.errorString());
    }
    MenuWindow {}
    // Notification server and popups (replaces mako).
    NotificationPopups {}
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    // Left module: focused window + window/workspace switcher.
    Variants {
        model: Quickshell.screens
        WindowSwitcher {}
    }
    // Frozen picture of the screen while a region screenshot is selected.
    Variants {
        model: Quickshell.screens
        FreezeOverlay {}
    }
    // Window switcher list (Mod+Tab / Alt+Tab), drawn over the left module.
    Variants {
        model: Quickshell.screens
        SwitcherList {}
    }
}
