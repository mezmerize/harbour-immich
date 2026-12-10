import QtQuick 2.6
import Sailfish.Silica 1.0

Column {
    id: header

    property Flickable flickable: null
    property var heroAssetIds: []
    property real heroHeight: 0
    property string title: ""
    property bool running: true

    property Component overlayContent: null
    property Component fallbackContent: null

    property Item overlayItem: null

    function createOverlay() {
        if (overlayItem) overlayItem.destroy()
        overlayItem = overlayContent ? overlayContent.createObject(heroRotator) : null
    }

    onOverlayContentChanged: createOverlay()

    Component.onCompleted: createOverlay()

    HeroImageRotator {
        id: heroRotator
        flickable: header.flickable
        width: parent.width
        height: header.heroAssetIds.length > 0 ? header.heroHeight : 0
        assetIds: header.heroAssetIds
        active: header.running && header.heroAssetIds.length > 0
        visible: header.heroAssetIds.length > 0
    }

    // No hero images (most likely due to no assets at all)
    Column {
        width: parent.width
        visible: header.heroAssetIds.length === 0

        PageHeader {
            title: header.title
        }

        Loader {
            width: parent.width
            sourceComponent: header.fallbackContent
        }
    }
}
