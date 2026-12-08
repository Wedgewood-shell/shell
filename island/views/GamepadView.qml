import QtQuick
import Quickshell
import "../.."

// Controller prompt: "Launch Niriplay?" with Yes / No. The controller drives it
// (IslandController.gamepadAction): left/right move the highlight, A picks, B dismisses.
Item {
    id: view
    property bool active: IslandController.islandMode === "gamepad"
    readonly property int choice: IslandController.gamepadChoice
    implicitWidth: Theme.islandPromptWidth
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

    IconLabel {
        id: glyph
        anchors.verticalCenter: parent.verticalCenter
        x: 18
        text: Theme.g.gamepad
        color: Theme.highlight
        font.pointSize: Theme.pt(18)
    }
    Text {
        id: question
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: glyph.right
        anchors.leftMargin: 12
        text: "Launch Niriplay?"
        color: Theme.text
        font.family: Theme.fontFamily
        font.pointSize: Theme.pt(18)
        font.weight: Font.DemiBold
    }
    Row {
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: 14
        spacing: 8
        Repeater {
            model: ["Yes", "No"]
            Rectangle {
                id: option
                required property string modelData
                required property int index
                readonly property bool selected: view.choice === index
                width: 64
                height: 30
                radius: 0
                color: selected ? Theme.highlight : Theme.raised
                Behavior on color {
                    ColorAnimation {
                        duration: 160
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: option.modelData
                    color: option.selected ? Theme.background : Theme.text
                    font.family: Theme.fontFamily
                    font.pointSize: Theme.pt(16)
                    font.weight: Font.DemiBold
                    Behavior on color {
                        ColorAnimation {
                            duration: 160
                        }
                    }
                }
            }
        }
    }
}
