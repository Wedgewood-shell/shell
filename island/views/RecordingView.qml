import QtQuick
import Quickshell
import "../.."

// Base state of the screen recording: "Initializing Recording" with a spinner while
// the recorder starts, then a blinking dot, "Recording" and the elapsed time.
Item {
    id: view
    property bool active: IslandController.islandMode === "recording"
    implicitWidth: Theme.islandBaseWidth - 36
    implicitHeight: 42
    opacity: active ? 1 : 0
    scale: active ? 1 : 0.92
    Behavior on opacity {
        NumberAnimation {
            duration: Theme.fadeDuration
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: 260
            easing.type: Easing.OutCubic
        }
    }

    // Starting up
    Row {
        anchors.centerIn: parent
        spacing: 10
        opacity: CaptureService.starting ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fadeDuration
            }
        }
        Spinner {
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            color: Theme.danger
            running: view.active && CaptureService.starting
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "Initializing Recording"
            color: Theme.text
            font.family: Theme.fontFamily
            font.pointSize: Theme.pt(18)
            font.weight: Font.DemiBold
        }
    }

    // Recording
    Item {
        anchors.fill: parent
        opacity: CaptureService.starting ? 0 : 1
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fadeDuration
            }
        }
        RecBlink {
            id: dot
            anchors.verticalCenter: parent.verticalCenter
            x: 18
            running: view.active && !CaptureService.starting
        }
        Text {
            anchors.centerIn: parent
            text: "Recording"
            color: Theme.text
            font.family: Theme.fontFamily
            font.pointSize: Theme.pt(19)
            font.weight: Font.DemiBold
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right
            anchors.rightMargin: 18
            text: Theme.clockTime(CaptureService.recSecs)
            color: Theme.danger
            font.family: Theme.fontFamily
            font.features: Theme.tabularFigures
            font.pointSize: Theme.pt(18)
            font.weight: Font.DemiBold
        }
    }
}
