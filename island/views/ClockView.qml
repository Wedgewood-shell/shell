import QtQuick
import Quickshell
import "../.."

Item {
    id: view
    property bool active: IslandController.islandMode === "clock"
    implicitWidth: Theme.islandBaseWidth - 36
    implicitHeight: 42
    Text {
        id: titleText
        anchors.centerIn: parent
        width: Math.min(implicitWidth, Math.max(0, view.width - 36))
        elide: Text.ElideRight
        text: SystemService.clockText
        color: Theme.text
        font.family: Theme.fontFamily
        font.features: Theme.tabularFigures
        font.pointSize: Theme.pt(19)
        font.weight: Font.DemiBold
        opacity: (!view.active) ? 0 : 1
        scale: (!view.active) ? 0.92 : 1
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
    }
}
