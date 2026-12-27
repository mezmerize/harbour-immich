import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: viewer
    anchors.fill: parent

    // Zoom / pan / swipe / dismiss state for ZoomSwipeArea
    property real imageScale: 1.0
    property real panX: 0
    property real panY: 0
    property bool zoomed: imageScale > 1.05
    property real slideOffset: 0
    property real dragOffsetY: 0
    property bool draggingVertical: false
    property real dismissThreshold: viewer.height * 0.2
    property real dragOpacity: draggingVertical ? Math.max(0.2, 1.0 - Math.abs(dragOffsetY) / (viewer.height * 0.5)) : 1.0
    property bool controlsShown: true

    // Image
    property Component viewportContent: null
    property var sourceForIndex: null
    property int swipeIndex: -1
    property int swipeCount: 0
    property url mainSource: ""
    property string thumbhashSource: ""
    property url fullResSource: ""
    property bool neighborImagesReady: true
    property int decodeSize: Math.max(Screen.width, Screen.height)
    property real mainSourceSizeWidth: decodeSize
    property real mainSourceSizeHeight: decodeSize
    property string errorText: ""
    property alias mainImage: assetImage
    property alias transitionCover: transitionCover
    property Component extraContent: null

    // Swipe area
    property bool swipeAreaEnabled: true
    property bool enableZoom: true
    property bool wrapAround: false
    property bool isVideo: false
    property Item imageTarget: assetImage

    // Video
    property alias videoPlayer: videoPlayer
    property bool videoVisible: false
    property string videoId: ""
    property string videoFilePath: ""
    property url videoPosterSource: ""
    property string videoThumbhash: ""
    property bool videoControlsEnabled: true
    property real videoControlsBottomMargin: 0

    // Chrome
    property string releaseText: ""
    property string dragText: ""
    property var peekAssetInfo: null
    property string peekAssetId: ""
    property alias actions: actionRow.data
    property alias notification: notification
    property real actionBarHeight: actionBar.height
    property Component bottomContent: null
    readonly property alias bottomItem: bottomLoader.item
    readonly property alias viewportItem: viewportLoader.item
    property bool backButtonVisible: true

    signal tapped()
    signal prevRequested()
    signal nextRequested()
    signal dismissRequested()
    signal infoRequested()
    signal videoLoaded()
    signal videoFinished()
    signal videoPlaybackFailed()
    signal videoControlsVisibility(bool visible)

    function resetView() {
        imageScale = 1.0
        panX = 0
        panY = 0
    }

    DismissDragBackdrop {
        anchors.fill: parent
        dragOpacity: viewer.dragOpacity
        dragOffsetY: viewer.dragOffsetY
        draggingVertical: viewer.draggingVertical
        dismissThreshold: viewer.dismissThreshold
        releaseText: viewer.releaseText
        dragText: viewer.dragText
        z: -1
    }

    AssetInfoPeek {
        dragOffsetY: viewer.dragOffsetY
        openThreshold: viewer.dismissThreshold
        assetInfo: viewer.peekAssetInfo
        assetId: viewer.peekAssetId
    }

    // Main content container
    Item {
        id: contentContainer
        anchors.fill: parent
        opacity: viewer.dragOpacity
        transform: Translate { y: viewer.dragOffsetY }

        // Image viewport with prev/current/next for horizontal peek
        Item {
            id: imageViewport
            anchors.fill: parent
            clip: true
            visible: viewer.viewportContent === null

            // Previous asset (left of current)
            Image {
                id: prevImage
                x: -imageViewport.width + viewer.slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                source: viewer.neighborImagesReady && viewer.sourceForIndex !== null ? viewer.sourceForIndex(viewer.swipeIndex - 1) : ""
                sourceSize.width: viewer.decodeSize
                sourceSize.height: viewer.decodeSize
                asynchronous: true
                cache: true
                autoTransform: true
            }

            // Thumbhash placeholder for current asset
            Image {
                id: thumbhashPlaceholder
                x: viewer.zoomed ? 0 : viewer.slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                source: viewer.thumbhashSource
                visible: assetImage.status !== Image.Ready && !viewer.zoomed
                asynchronous: false
                smooth: true
                cache: true
            }

            // Current asset image
            Image {
                id: assetImage
                x: viewer.zoomed ? 0 : viewer.slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                autoTransform: true
                source: viewer.mainSource
                sourceSize.width: viewer.mainSourceSizeWidth
                sourceSize.height: viewer.mainSourceSizeHeight
                asynchronous: true
                smooth: true
                scale: viewer.imageScale
                transformOrigin: Item.Center

                onStatusChanged: {
                    if (status === Image.Ready && transitionCover.visible) {
                        transitionCover.visible = false
                        transitionCover.source = ""
                    }
                }

                transform: Translate {
                    x: viewer.panX
                    y: viewer.panY
                }

                LoadingIndicator {
                    anchors.centerIn: parent
                    loading: assetImage.status === Image.Loading && viewer.thumbhashSource === ""
                }

                Label {
                    anchors.centerIn: parent
                    visible: viewer.errorText !== "" && assetImage.status === Image.Error
                    text: viewer.errorText
                    color: Theme.lightSecondaryColor
                }
            }

            // Bigger resolution image for zoom
            Image {
                id: fullResolutionImage
                x: assetImage.x
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                autoTransform: true
                source: viewer.fullResSource
                sourceSize.width: 4096
                sourceSize.height: 4096
                asynchronous: true
                smooth: true
                visible: status === Image.Ready
                scale: viewer.imageScale
                transformOrigin: Item.Center

                transform: Translate {
                    x: viewer.panX
                    y: viewer.panY
                }
            }

            // Next asset (right of current)
            Image {
                id: nextImage
                x: imageViewport.width + viewer.slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                source: viewer.neighborImagesReady && viewer.sourceForIndex !== null ? viewer.sourceForIndex(viewer.swipeIndex + 1) : ""
                sourceSize.width: viewer.decodeSize
                sourceSize.height: viewer.decodeSize
                asynchronous: true
                cache: true
                autoTransform: true
            }

            // Transition cover to prevent flash during asset switch
            Image {
                id: transitionCover
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                sourceSize.width: viewer.decodeSize
                sourceSize.height: viewer.decodeSize
                visible: false
                asynchronous: false
                cache: true
                autoTransform: true
                z: 2
            }
        }

        Loader {
            id: viewportLoader
            anchors.fill: parent
            sourceComponent: viewer.viewportContent
        }

        VideoPlayer {
            id: videoPlayer
            x: viewer.zoomed ? 0 : viewer.slideOffset
            width: viewer.width
            height: viewer.height
            z: 2
            visible: viewer.videoVisible
            videoId: viewer.videoId
            filePath: viewer.videoFilePath
            posterSource: viewer.videoPosterSource
            controlsEnabled: viewer.videoControlsEnabled
            thumbhash: viewer.videoThumbhash
            controlsBottomMargin: viewer.videoControlsBottomMargin
            onLoaded: {
                if (transitionCover.visible) {
                    transitionCover.visible = false
                    transitionCover.source = ""
                }
                viewer.videoLoaded()
            }
            onControlsVisibleChanged: {
                if (viewer.isVideo) viewer.controlsShown = controlsVisible
                viewer.videoControlsVisibility(controlsVisible)
            }
            onFinished: viewer.videoFinished()
            onPlaybackFailed: viewer.videoPlaybackFailed()
        }

        ZoomSwipeArea {
            anchors.fill: parent
            z: 1
            visible: viewer.swipeAreaEnabled
            stateTarget: viewer
            imageTarget: viewer.imageTarget
            viewportWidth: viewer.width
            viewportHeight: viewer.height
            currentIndex: viewer.swipeIndex
            totalCount: viewer.swipeCount
            enableZoom: viewer.enableZoom
            wrapAround: viewer.wrapAround
            onTapped: {
                if (viewer.isVideo) {
                    videoPlayer.toggleControls()
                } else {
                    viewer.controlsShown = !viewer.controlsShown
                }
                viewer.tapped()
            }
            onPrevRequested: {
                transitionCover.source = prevImage.source
                transitionCover.visible = true
                viewer.prevRequested()
            }
            onNextRequested: {
                transitionCover.source = nextImage.source
                transitionCover.visible = true
                viewer.nextRequested()
            }
            onDismissRequested: viewer.dismissRequested()
            onInfoRequested: viewer.infoRequested()
        }

        // Extra page-provided foreground content (e.g. backed-up label)
        Loader {
            anchors.fill: parent
            sourceComponent: viewer.extraContent
            z: 10
        }

        // Back button (top-right)
        IconButton {
            id: backButton
            anchors {
                top: parent.top
                right: parent.right
                topMargin: Theme.paddingLarge
                rightMargin: Theme.horizontalPageMargin
            }
            icon.source: "image://theme/icon-m-reset"
            icon.color: Theme.lightPrimaryColor
            visible: viewer.backButtonVisible && opacity > 0
            opacity: (viewer.controlsShown && !viewer.zoomed && !viewer.draggingVertical) ? 1.0 : 0.0
            Behavior on opacity { FadeAnimation { duration: 200 } }
            onClicked: viewer.dismissRequested()
            z: 10
        }

        // Bottom action bar
        Rectangle {
            id: actionBar
            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }
            height: actionRow.height
            color: Theme.rgba("black", 0.6)
            visible: viewer.bottomContent === null && opacity > 0
            opacity: (viewer.controlsShown && !viewer.zoomed && !viewer.draggingVertical) ? 1.0 : 0.0
            Behavior on opacity { FadeAnimation { duration: 200 } }
            z: 10

            // Gradient top edge
            Rectangle {
                anchors.bottom: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: Theme.paddingLarge * 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 1.0; color: Theme.rgba("black", 0.6) }
                }
            }

            ActionButtonRow {
                id: actionRow
                anchors.centerIn: parent
                width: parent.width
            }
        }

        Loader {
            id: bottomLoader
            anchors.fill: parent
            sourceComponent: viewer.bottomContent
            z: 10
        }

        NotificationBanner {
            id: notification
            anchors.bottom: parent.bottom
            anchors.bottomMargin: bottomLoader.item ? bottomLoader.item.height : actionBar.height
            z: 10
        }
    }
}
