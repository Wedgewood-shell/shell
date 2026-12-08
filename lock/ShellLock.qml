pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "file:///usr/local/share/wedgewood-access/auth" as Access
import ".."

// The shell holds the session lock itself, so that its island becomes the unlock dialog
// (lock/LockScreen.qml) and the dialog becomes the island again. Authentication, the
// wallpaper's Lock mode and the boot lock come from Wedgewood Access's LockSession; the
// standalone Wedgewood Access lock screen takes over whenever the shell can't hold the lock
// (see `wedgewood-lock`, which locks through the `wedgewoodLock` IPC target and watches the
// shell while locked).
//
// Unlocking: the dialog collapses into the island where the bar draws it; a copy of the
// island on its own layer surface (niri `skip-lock-transition`, see HandoffWindow) then
// stands still while the desktop zooms back in, until the bar shows its own island again.
Scope {
    id: shellLock

    property string pamDirectory: "/etc/pam.d"
    property string pamService: "wedgewood-access"

    // Identifies this shell instance to `wedgewood-lock`'s watchdog.
    readonly property string token: Math.floor(Math.random() * 1e12).toString(36) + Date.now().toString(36)
    // The real Unix account (not a login-name environment variable).
    property string account: ""
    property string reason: ""
    // The dialog is open (on every output), rather than just the island.
    property bool expanded: false
    // The lock screen's island copy shows what the bar's does; before anyone authenticated
    // (boot, waking), only the clock.
    property bool liveIsland: false
    // Fade the lock screen in (nothing was on screen before: boot, wake, a restarted shell).
    property bool fadeIn: false
    // The unlock handoff windows exist.
    property bool handoff: false
    // "unlocked", "locked" or "unlocking" (from authenticating until the handoff is over).
    property string phase: "unlocked"
    readonly property alias session: session
    readonly property date now: clock.date
    readonly property bool acceptingInput: expanded && session.secure && !session.authenticated
                                           && (!session.pamActive || session.waitingForResponse)
    // Locks started for sleep show only the island until waking.
    readonly property bool forSleep: reason === "sleep" || reason === "lid-sleep"

    function stateText(): string {
        return !session.locked ? "unlocked" : session.secure ? "locked" : "locking";
    }

    function lockSession(why: string, ack: string): bool {
        if (account === "")
            return false;
        // Locking again while the last unlock's handoff is still running: end it now.
        if (phase === "unlocking" && !session.locked)
            finishHandoff();
        if (phase !== "unlocked")
            return true;
        reason = why;
        liveIsland = !["sleep", "lid-sleep", "boot", "wake", "resume"].includes(why);
        fadeIn = ["boot", "wake", "resume"].includes(why);
        expanded = false;
        session.lockReason = why;
        session.autoStart = why === "boot";
        session.bootLockAck = ack;
        phase = "locked";
        session.locked = true;
        // The copy is on screen first; then the bar hides its own beneath it.
        hideBarIsland.restart();
        if (!forSleep)
            openDialog.restart();
        return true;
    }

    function expand(): void {
        if (phase === "locked" && !session.authenticated)
            expanded = true;
    }

    function finishHandoff(): void {
        releaseAfterCollapse.stop();
        showBarIsland.stop();
        dropHandoff.stop();
        LockController.barIslandHidden = false;
        handoff = false;
        phase = "unlocked";
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Process {
        running: true
        command: ["/usr/bin/id", "-un"]
        stdout: StdioCollector {
            onStreamFinished: shellLock.account = text.trim()
        }
    }

    Access.LockSession {
        id: session
        account: shellLock.account
        pamDirectory: shellLock.pamDirectory
        pamService: shellLock.pamService
        // Released by the handoff, once the dialog has collapsed into the island.
        autoRelease: false
        wallpaperCommand: Quickshell.env("WEDGEWOOD_WALLPAPERCTL") ?? ""
        unlockCommand: Quickshell.env("WEDGEWOOD_UNLOCK_COMMAND") ?? ""

        surface: WlSessionLockSurface {
            id: surface
            // The wallpaper (niri show-under-lock-screen) or niri's lock color shows through.
            color: "transparent"
            LockScreen {
                anchors.fill: parent
                screenName: surface.screen ? surface.screen.name : ""
                shellLock: shellLock
            }
        }

        onAuthenticatedChanged: {
            if (!authenticated)
                return;
            shellLock.phase = "unlocking";
            shellLock.liveIsland = true;
            shellLock.handoff = true;
            shellLock.expanded = false;
            releaseAfterCollapse.restart();
        }
        onLockFailed: shellLock.finishHandoff()
        onReleased: showBarIsland.restart()
    }

    Timer {
        id: hideBarIsland
        interval: 80
        onTriggered: LockController.barIslandHidden = true
    }
    Timer {
        id: openDialog
        interval: shellLock.fadeIn ? 220 : 80
        onTriggered: shellLock.expand()
    }
    // The dialog has collapsed into the island (and the handoff windows are up): unlock.
    Timer {
        id: releaseAfterCollapse
        interval: Theme.morphDuration + 60
        onTriggered: session.release()
    }
    // niri's unlock transition (350 ms) is over: the bar shows its island again, under the
    // handoff copy, which goes once the bar has drawn it.
    Timer {
        id: showBarIsland
        interval: 420
        onTriggered: {
            LockController.barIslandHidden = false;
            dropHandoff.restart();
        }
    }
    Timer {
        id: dropHandoff
        interval: 150
        onTriggered: shellLock.finishHandoff()
    }

    // Open the dialog when the system wakes from the sleep this lock was started for.
    Process {
        running: shellLock.phase === "locked" && shellLock.forSleep && !shellLock.expanded
        command: ["/usr/bin/gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1",
                  "--object-path", "/org/freedesktop/login1"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("PrepareForSleep") && line.includes("(false"))
                    shellLock.expand();
            }
        }
    }

    Variants {
        model: shellLock.handoff ? Quickshell.screens : []
        HandoffWindow {}
    }

    IpcHandler {
        target: "wedgewoodLock"

        // Lock with the Wedgewood shell; answers "<token> <state>" (state "unavailable" if
        // the shell can't lock yet).
        function lock(reason: string, ack: string): string {
            const ok = shellLock.lockSession(reason, ack);
            return shellLock.token + " " + (ok ? shellLock.stateText() : "unavailable");
        }
        // "<token> <state>": unlocked, locking (not yet confirmed by niri) or locked.
        function state(): string {
            return shellLock.token + " " + shellLock.stateText();
        }
    }
}
