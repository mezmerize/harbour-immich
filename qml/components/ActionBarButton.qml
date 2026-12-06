import QtQuick 2.6
import Sailfish.Silica 1.0

BackgroundItem {
    id: button

    property alias iconSource: icon.source
    property string text
    property color color: Theme.primaryColor
    property bool active: false
    readonly property color effectiveColor: (highlighted || active) ? Theme.highlightColor : color

    width: parent && parent.buttonWidth !== undefined ? parent.buttonWidth : implicitWidth
    height: parent && parent.buttonHeight !== undefined ? parent.buttonHeight : implicitHeight
    highlightedColor: "transparent"

    Column {
        anchors.centerIn: parent
        spacing: Theme.paddingSmall /2

        Icon {
            id: icon
            anchors.horizontalCenter: parent.horizontalCenter
            width: Theme.iconSizeSmallPlus
            height: Theme.iconSizeSmallPlus
            color: button.effectiveColor
        }

        Label {
            text: button.text
            width: button.width - 2 * Theme.paddingSmall
            font.pixelSize: Theme.fontSizeTiny
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            color: button.effectiveColor
        }
    }
}
