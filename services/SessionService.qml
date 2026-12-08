pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Singleton {
    id: root
    // ---- session / power menu ----
    property string sessionStage: "main"       // "main" | "reboot"
    property list<string> pendingPowerCommand: []

    function runSession(act) {
        const power = {
            shutdown: ["systemctl", "poweroff"],
            // kexec into the running kernel via the root-owned helper
            // (scripts/kexec-reboot.sh); plain reboot if it is unavailable.
            restart: ["sh", "-c", "sudo -n /usr/local/bin/wedgewood-kexec || systemctl reboot"],
            firmware: ["systemctl", "reboot", "--firmware-setup"]
        }
        if (power[act]) {
            if (pendingPowerCommand.length === 0) {
                pendingPowerCommand = power[act];
                powerDelay.start();
                recover.start();
            }
            return;
        }
        const cmds = {
            exit: "niri msg action quit",
            sleep: "systemctl suspend",
            lock: "/usr/local/bin/wedgewood-lock"
        }
        if (cmds[act])
            Quickshell.execDetached(["sh", "-c", "sleep 0.45; exec " + cmds[act]]);
    }

    Timer {
        id: powerDelay
        interval: 360
        onTriggered: {
            powerProcess.command = root.pendingPowerCommand;
            powerProcess.running = true;
        }
    }

    Timer {
        id: recover
        interval: 8000
        onTriggered: root.pendingPowerCommand = []
    }

    Process {
        id: powerProcess
        onExited: code => {
            if (code !== 0) {
                recover.stop();
                root.pendingPowerCommand = [];
            }
        }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: root.pendingPowerCommand.length > 0
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "wedgewood-power-fade"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}

            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: root.pendingPowerCommand.length > 0 ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.InOutQuad } }
            }
        }
    }
}
