import QtQuick 2.6
import Sailfish.Silica 1.0

BackgroundItem {
    id: gridItem

    property string assetId
    property bool isFavorite
    property bool isSelected
    property bool isVideo
    property bool isLocal: false
    property string localPath: ""
    property int assetIndex: -1
    property string thumbhash: ""
    property string duration: ""
    property string stackId: ""
    property int stackAssetCount: 0
    property string livePhotoVideoId: ""
    property int imageSize: Math.max(64, Math.ceil(Math.max(width, height) * Theme.pixelRatio))
    property bool isHighlighted: false
    property QtObject feedbackEffect: null
    property bool highlightRunning: false

    function formatDuration(dur) {
        var ms = Number(dur)
        if (isNaN(ms) || ms <= 0) return ""
        var total = Math.floor(ms / 1000)
        var h = Math.floor(total / 3600)
        var m = Math.floor((total % 3600) / 60)
        var s = total % 60
        if (h > 0) return h + ":" + (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s
        return m + ":" + (s < 10 ? "0" : "") + s
    }

    signal addToSelection()

    onIsSelectedChanged: {
        if (isSelected && feedbackEffect) {
            feedbackEffect.play()
        }
    }

    Image {
        id: thumbhashImage
        anchors.fill: parent
        anchors.margins: 2
        fillMode: Image.PreserveAspectCrop
        source: thumbhash ? "image://thumbhash/" + thumbhash : ""
        visible: thumbnail.status !== Image.Ready
        asynchronous: false
        smooth: true
        cache: true
    }

    Image {
        id: thumbnail
        anchors.fill: parent
        anchors.margins: 2
        fillMode: Image.PreserveAspectCrop
        source: isLocal ? (localPath ? "image://localthumbnail/crop/" + localPath : "") : (assetId ? "image://immich/thumbnail/" + assetId : "")
        asynchronous: true
        smooth: false
        cache: true
        sourceSize.width: imageSize
        sourceSize.height: imageSize

        Rectangle {
            anchors.fill: parent
            color: Theme.rgba(Theme.highlightBackgroundColor, 0.1)
            visible: thumbnail.status === Image.Loading && !thumbhash
        }

        Loader {
            anchors.centerIn: parent
            active: thumbnail.status === Image.Loading && !thumbhash
            sourceComponent: Component {
                LoadingIndicator {
                    loading: true
                    useMonochrome: true
                }
            }
        }

        Loader {
            anchors.centerIn: parent
            active: thumbnail.status === Image.Error && !thumbhash
            sourceComponent: Component {
                Icon {
                    source: gridItem.isVideo ? "image://theme/icon-m-video" : "image://theme/icon-m-image"
                    opacity: 0.3
                }
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: isSelected ? Theme.rgba(Theme.highlightBackgroundColor, 0.2) : "transparent"
        border.width: isSelected ? 2 : 0
        border.color: Theme.highlightColor
        z: 10
    }

    // Video duration bar
    Loader {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        active: gridItem.isVideo
        sourceComponent: Component {
            Rectangle {
                height: durationRow.height + Theme.paddingSmall
                color: Theme.rgba(Theme.highlightDimmerColor, 0.8)

                Row {
                    id: durationRow
                    anchors.centerIn: parent
                    spacing: Theme.paddingSmall / 2

                    Icon {
                        source: "image://theme/icon-m-play"
                        width: Theme.iconSizeExtraSmall
                        height: Theme.iconSizeExtraSmall
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Label {
                        text: gridItem.formatDuration(gridItem.duration)
                        font.pixelSize: Theme.fontSizeTiny
                        color: Theme.primaryColor
                        visible: text !== ""
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }

    // Favorite icon
    Icon {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: Theme.paddingSmall
        width: Theme.iconSizeSmall
        height: Theme.iconSizeSmall
        source: "image://theme/icon-m-favorite-selected"
        visible: isFavorite && !isLocal
    }

    // Stack indicator
    Icon {
        id: stackIcon
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.paddingSmall
        width: Theme.iconSizeSmall
        height: Theme.iconSizeSmall
        source: "image://theme/icon-m-levels"
        visible: stackId !== "" && stackAssetCount > 1
    }

    // Motion photo indicator
    Icon {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.paddingSmall
        width: Theme.iconSizeSmall
        height: Theme.iconSizeSmall
        source: "image://theme/icon-m-video"
        visible: settingsManager.motionPhotosEnabled && livePhotoVideoId !== "" && !stackIcon.visible
    }

    // Backup status indicator
    Icon {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: Theme.paddingSmall
        width: Theme.iconSizeSmall
        height: Theme.iconSizeSmall
        source: "image://theme/icon-m-cloud-download"
        visible: !isLocal && settingsManager.backupEnabled && settingsManager.backupShowStatusIcon && assetId !== "" && (backupManager.backupStatusVersion, backupManager.isAssetBackedUp(assetId))
    }

    // Local-only asset indicator
    Icon {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.margins: Theme.paddingSmall
        width: Theme.iconSizeSmall
        height: Theme.iconSizeSmall
        source: "image://theme/icon-m-phone"
        opacity: 0.9
        visible: isLocal
    }

    // Highlight overlay for scroll-to-asset
    Loader {
        id: highlightLoader
        anchors.fill: parent
        z: 15
        active: gridItem.isHighlighted || gridItem.highlightRunning
        sourceComponent: Component {
            Rectangle {
                id: highlightOverlay
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                border.width: 2
                border.color: Theme.highlightColor
                opacity: 0

                function startAnim() { highlightAnim.start() }
                function stopAnim() { highlightAnim.stop(); opacity = 0 }

                SequentialAnimation {
                    id: highlightAnim
                    loops: 2
                    onRunningChanged: gridItem.highlightRunning = running
                    NumberAnimation { target: highlightOverlay; property: "opacity"; from: 0; to: 1; duration: 300; easing.type: Easing.OutQuad }
                    NumberAnimation { target: highlightOverlay; property: "opacity"; from: 1; to: 0; duration: 500; easing.type: Easing.InQuad }
                }
            }
        }
        onLoaded: if (gridItem.isHighlighted) item.startAnim()
    }

    onIsHighlightedChanged: {
        if (!highlightLoader.item) return
        if (isHighlighted) {
            highlightLoader.item.startAnim()
        } else {
            highlightLoader.item.stopAnim()
        }
    }
}
