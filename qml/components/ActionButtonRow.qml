import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: buttonRow

    property bool landscape: width > Screen.width
    default property alias buttons: contentRow.data
    readonly property int buttonCount: {
        var count = 0
        for (var i = 0; i < contentRow.children.length; i++) {
            var child = contentRow.children[i]
            if (child.visible && child.text !== undefined) count++
        }
        return count
    }
    readonly property real buttonWidth: buttonCount > 0 ? (landscape ? Math.min(Theme.itemSizeHuge, width / buttonCount) : width / buttonCount) : 0
    readonly property bool labelsNeedTwoLines: {
        if (buttonWidth <= 0) return false
        var labelWidth = buttonWidth - 2 * Theme.paddingSmall
        for (var i = 0; i < contentRow.children.length; i++) {
            var child = contentRow.children[i]
            if (child.visible && child.text !== undefined && labelMetrics.advanceWidth(child.text) > labelWidth) return true
        }
        return false
    }

    height: Math.max(Theme.itemSizeMedium, Theme.iconSizeSmallPlus + (labelsNeedTwoLines ? 2 : 1) * labelMetrics.height + Theme.paddingSmall / 2 + 2 * Theme.paddingSmall)

    FontMetrics {
        id: labelMetrics
        font.pixelSize: Theme.fontSizeTiny
        font.family: Theme.fontFamily
    }

    Row {
        id: contentRow
        anchors.centerIn: parent

        property real buttonWidth: buttonRow.buttonWidth
        property real buttonHeight: buttonRow.height
    }
}
