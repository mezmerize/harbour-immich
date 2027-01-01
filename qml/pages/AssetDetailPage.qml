import QtQuick 2.6
import Sailfish.Silica 1.0
import QtFeedback 5.0
import "../components"

Page {
    id: page

    ThemeEffect {
        id: hapticFeedback
        effect: ThemeEffect.Press
    }

    property string assetId
    property bool isLocal: false
    property string currentPath: ""
    property string currentFileName: ""
    property bool isFavorite: false
    property bool isVideo: false
    property var assetInfo: null
    property int currentIndex: -1
    property var albumAssets: null
    property string albumId: ""
    property var assetModel: timelineModel
    property int totalAssets: albumAssets ? albumAssets.length : (assetModel ? assetModel.totalCount : 0)
    property string thumbhash: ""
    property string currentThumbhash: assetInfo && assetInfo.thumbhash ? assetInfo.thumbhash : thumbhash
    property int pendingNavigationIndex: -1
    property bool isLockedAsset: false
    property bool isTrashedAsset: false
    property bool isOwnedByOther: assetInfo ? (assetInfo.ownerId !== undefined && assetInfo.ownerId !== authManager.userId) : false
    property bool partnerShowInTimeline: false
    property string livePhotoVideoId: ""
    property bool motionPlaying: false
    property bool motionAvailable: settingsManager.motionPhotosEnabled && livePhotoVideoId !== "" && !isVideo

    // Zoom + pan state
    property real imageScale: 1.0
    property real panX: 0
    property real panY: 0
    property bool zoomed: imageScale > 1.05
    readonly property int decodeSize: Math.max(Screen.width, Screen.height)
    property bool neighborImagesReady: !isLocal || assetImage.status !== Image.Loading

    // Horizontal slide state (for prev/next peek)
    property real slideOffset: 0

    // Vertical drag-to-dismiss state
    property real dragOffsetY: 0
    property bool draggingVertical: false
    property real dismissThreshold: page.height * 0.2
    property real dragOpacity: draggingVertical ? Math.max(0.2, 1.0 - Math.abs(dragOffsetY) / (page.height * 0.5)) : 1.0
    property bool controlsShown: true

    function getAssetSource(index) {
        if (index < 0 || index >= totalAssets) return ""
        var asset = albumAssets ? albumAssets[index] : (assetModel ? assetModel.getAssetByAssetIndex(index) : null)
        if (!asset || !asset.id) return ""
        if (asset.isLocal) {
            return asset.type === "VIDEO" ? "image://localthumbnail/fit/" + asset.localPath : "file://" + asset.localPath
        }
        return "image://immich/detail/" + asset.id
    }

    function navigateToAsset(assetIndex) {
        if (assetIndex < 0 || assetIndex >= totalAssets) return

        imageScale = 1.0
        panX = 0
        panY = 0

        var asset = albumAssets ? albumAssets[assetIndex] : assetModel.getAssetByAssetIndex(assetIndex)
        if (!albumAssets && (!asset || !asset.id)) {
            var location = assetModel.getAssetLocation(assetIndex)
            if (location && location.bucketIndex !== undefined && location.bucketIndex >= 0) {
                pendingNavigationIndex = assetIndex
                assetModel.requestBucketLoad(location.bucketIndex)
            }
            return
        }
        if (asset && asset.id) {
            // Local file
            if (!albumAssets && asset.isLocal) {
                isLocal = true
                currentPath = asset.localPath || ""
                currentFileName = asset.fileName || ""
                assetInfo = assetDatabase.localAssetInfo(currentPath)
                isVideo = asset.type === "VIDEO"
                assetId = ""
                isFavorite = false
                thumbhash = ""
                currentIndex = assetIndex
                motionPlaying = false
                livePhotoVideoId = ""

                videoPlayer.active = isVideo
                return
            }
            // If timeline asset is a stack, replace with stack detail
            if (!albumAssets && asset.stackId && asset.stackId !== "") {
                pageStack.replace(Qt.resolvedUrl("StackDetailPage.qml"), {
                    "stackId": asset.stackId,
                    "primaryAssetId": asset.id,
                    "primaryIsFavorite": asset.isFavorite || false,
                    "primaryThumbhash": asset.thumbhash || "",
                    "timelineAssetIndex": assetIndex,
                    "assetModel": page.assetModel,
                    "controlsShown": page.controlsShown
                }, PageStackAction.Immediate)
                return
            }

            isLocal = false
            currentPath = ""
            currentFileName = ""
            isVideo = asset.type === "VIDEO"
            assetId = asset.id
            isFavorite = asset.isFavorite || false
            thumbhash = asset.thumbhash || ""
            currentIndex = assetIndex
            motionPlaying = false
            livePhotoVideoId = asset.livePhotoVideoId || ""

            videoPlayer.active = isVideo
            immichApi.getAssetInfo(assetId)
        } else {
            console.warn("AssetDetailPage: Invalid asset data at index", assetIndex)
        }
    }

    backNavigation: false
    backgroundColor: "transparent"

    onStatusChanged: {
        if (status === PageStatus.Active && isVideo && !videoPlayer.active) {
            videoPlayer.active = true
        } else if (status === PageStatus.Deactivating && (isVideo || motionPlaying)) {
            videoPlayer.pause()
        }
    }

    // Semi-transparent backdrop that fades during drag
    DismissDragBackdrop {
        anchors.fill: parent
        dragOpacity: page.dragOpacity
        dragOffsetY: page.dragOffsetY
        draggingVertical: page.draggingVertical
        dismissThreshold: page.dismissThreshold
        //% "Release to close"
        releaseText: qsTrId("assetDetailPage.releaseToClose")
        //% "Drag to close"
        dragText: qsTrId("assetDetailPage.dragToClose")
        z: -1
    }

    AssetInfoPeek {
        dragOffsetY: page.dragOffsetY
        openThreshold: page.dismissThreshold
        assetInfo: page.assetInfo
        assetId: page.isLocal ? page.currentFileName : page.assetId
    }

    // Main content container - moves vertically during drag-to-dismiss
    Item {
        id: contentContainer
        anchors.fill: parent
        opacity: dragOpacity
        transform: Translate { y: dragOffsetY }

        // Image viewport with prev/current/next for horizontal peek
        Item {
            id: imageViewport
            anchors.fill: parent
            clip: true

            // Previous asset (left of current)
            Image {
                id: prevImage
                x: -imageViewport.width + slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                source: neighborImagesReady ? getAssetSource(currentIndex - 1) : ""
                sourceSize.width: page.decodeSize
                sourceSize.height: page.decodeSize
                asynchronous: true
                cache: true
                autoTransform: true
            }

            // Thumbhash placeholder for current asset
            Image {
                id: thumbhashPlaceholder
                x: zoomed ? 0 : slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                source: currentThumbhash ? "image://thumbhash/" + currentThumbhash : ""
                visible: assetImage.status !== Image.Ready && !zoomed
                asynchronous: false
                smooth: true
                cache: true
            }

            // Current asset image
            Image {
                id: assetImage
                x: zoomed ? 0 : slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                autoTransform: true
                source: isLocal ? (isVideo || !currentPath ? "" : "file://" + currentPath) : ((assetId && !isVideo) ? "image://immich/detail/" + assetId : "")
                sourceSize.width: page.decodeSize
                sourceSize.height: page.decodeSize
                asynchronous: true
                smooth: true
                scale: imageScale
                transformOrigin: Item.Center

                onStatusChanged:  {
                    if (status === Image.Ready && transitionCover.visible) {
                        transitionCover.visible = false
                        transitionCover.source = ""
                    }
                }

                transform: Translate {
                    x: panX
                    y: panY
                }

                LoadingIndicator {
                    anchors.centerIn: parent
                    loading: assetImage.status === Image.Loading && !currentThumbhash
                }

                Label {
                    anchors.centerIn: parent
                    visible: assetImage.status === Image.Error
                    //% "Failed to load image"
                    text: qsTrId("assetDetailPage.failed")
                    color: Theme.lightSecondaryColor
                }
            }

            // Bigger resolution local image for zoom
            Image {
                id: fullResolutionImage
                x: assetImage.x
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                autoTransform: true
                source: (isLocal && !isVideo && zoomed && currentPath) ? "file://" + currentPath : ""
                sourceSize.width: 4096
                sourceSize.height: 4096
                asynchronous: true
                smooth: true
                visible: status === Image.Ready
                scale: imageScale
                transformOrigin: Item.Center

                transform: Translate {
                    x: panX
                    y: panY
                }
            }

            // Next asset (right of current)
            Image {
                id: nextImage
                x: imageViewport.width + slideOffset
                width: imageViewport.width
                height: imageViewport.height
                fillMode: Image.PreserveAspectFit
                source: neighborImagesReady ? getAssetSource(currentIndex + 1) : ""
                sourceSize.width: page.decodeSize
                sourceSize.height: page.decodeSize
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
                sourceSize.width: page.decodeSize
                sourceSize.height: page.decodeSize
                visible: false
                asynchronous: false
                cache: true
                autoTransform: true
                z: 2
            }
        }

        VideoPlayer {
            id: videoPlayer
            x: zoomed ? 0 : slideOffset
            width: page.width
            height: page.height
            z: 2
            visible: page.isVideo || page.motionPlaying
            videoId: (page.isVideo && !page.isLocal) ? page.assetId : (page.motionPlaying ? page.livePhotoVideoId : "")
            filePath: (page.isLocal && page.isVideo) ? page.currentPath : ""
            posterSource: page.motionPlaying ? (page.assetId ? "image://immich/detail/" + page.assetId : "") : (page.isVideo ? (page.isLocal ? (page.currentPath ? "image://localthumbnail/fit/" + page.currentPath : "") : (page.assetId ? "image://immich/detail/" + page.assetId : "")) : "")
            controlsEnabled: !page.motionPlaying
            thumbhash: page.currentThumbhash
            controlsBottomMargin: actionBar.height
            onLoaded: {
                if (transitionCover.visible) {
                    transitionCover.visible = false
                    transitionCover.source = ""
                }
            }
            onControlsVisibleChanged: {
                if (page.isVideo) page.controlsShown = controlsVisible
            }
            onFinished: {
                if (page.motionPlaying) {
                    page.motionPlaying = false
                    videoPlayer.active = false
                }
            }
            onPlaybackFailed: {
                if (page.motionPlaying) {
                    page.motionPlaying = false
                    videoPlayer.active = false
                    //% "Failed to play motion photo"
                    notification.showError(qsTrId("notification.motionPhotoFailed"))
                }
            }
        }

        ZoomSwipeArea {
            anchors.fill: parent
            z: 1
            stateTarget: page
            imageTarget: assetImage
            viewportWidth: page.width
            viewportHeight: page.height
            currentIndex: page.currentIndex
            totalCount: page.totalAssets
            enableZoom: !page.isVideo && !page.motionPlaying
            onTapped: {
                if (page.isVideo) {
                    videoPlayer.toggleControls()
                } else {
                    page.controlsShown = !page.controlsShown
                }
            }
            onPrevRequested: {
                transitionCover.source = prevImage.source
                transitionCover.visible = true
                page.navigateToAsset(page.currentIndex - 1)
            }
            onNextRequested: {
                transitionCover.source = nextImage.source
                transitionCover.visible = true
                page.navigateToAsset(page.currentIndex + 1)
            }
            onDismissRequested: pageStack.pop()
            onInfoRequested: {
                if (page.isLocal) {
                    pageStack.push(Qt.resolvedUrl("DeviceAssetInfoPage.qml"), {
                        filePath: page.currentPath,
                        backedUp: false
                    })
                } else {
                    pageStack.push(Qt.resolvedUrl("AssetInfoPage.qml"), {
                        assetId: assetId,
                        assetInfo: assetInfo
                    })
                }
            }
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
            visible: opacity > 0
            opacity: (controlsShown && !zoomed && !draggingVertical) ? 1.0 : 0.0
            Behavior on opacity { FadeAnimation { duration: 200 } }
            onClicked: pageStack.pop()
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
            visible: opacity > 0
            opacity: (controlsShown && !zoomed && !draggingVertical) ? 1.0 : 0.0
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

                ActionBarButton {
                    iconSource: isFavorite ? "image://theme/icon-m-favorite-selected" : "image://theme/icon-m-favorite"
                    color: Theme.lightPrimaryColor
                    text: isFavorite
                        //% "Unfavorite"
                        ? qsTrId("actionBar.unfavorite")
                        //% "Favorite"
                        : qsTrId("actionBar.favorite")
                    visible: !isOwnedByOther && !page.isLocal
                    onClicked: {
                        hapticFeedback.play()
                        immichApi.toggleFavorite([assetId], !isFavorite)
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-cloud-download"
                    color: Theme.lightPrimaryColor
                    //% "Download"
                    text: qsTrId("actionBar.download")
                    visible: !page.isLocal
                    onClicked: {
                        hapticFeedback.play()
                        immichApi.downloadAsset(assetId)
                        //% "Downloading"
                        notification.show(qsTrId("notification.downloading"))
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-share"
                    color: Theme.lightPrimaryColor
                    //% "Share"
                    text: qsTrId("actionBar.share")
                    visible: !isLockedAsset && !isTrashedAsset && !page.isLocal
                    onClicked: {
                        pageStack.push(Qt.resolvedUrl("SharePage.qml"), {
                            shareType: "INDIVIDUAL",
                            assetIds: [assetId]
                        })
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-search"
                    color: Theme.lightPrimaryColor
                    //% "Similar"
                    text: qsTrId("actionBar.similar")
                    visible: !page.isLocal
                    onClicked: {
                        pageStack.push(Qt.resolvedUrl("SearchResultsPage.qml"), {
                            smartSearchAssetId: assetId
                        })
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-video"
                    color: Theme.lightPrimaryColor
                    active: page.motionPlaying
                    //% "Motion"
                    text: qsTrId("actionBar.motion")
                    visible: page.motionAvailable && !page.isLocal
                    onClicked: {
                        if (!page.motionPlaying) {
                            hapticFeedback.play()
                            page.motionPlaying = true
                            videoPlayer.active = true
                        }
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-whereami"
                    color: Theme.lightPrimaryColor
                    //% "Timeline"
                    text: qsTrId("actionBar.timeline")
                    visible: ((!isLockedAsset && !isTrashedAsset && !isOwnedByOther) || (isOwnedByOther && partnerShowInTimeline)) && !page.isLocal
                    onClicked: {
                        pageStack.pop(pageStack.find(function(p) {
                            return p.objectName === "timelinePage"
                        }))
                        timelineModel.scrollToAsset(assetId)
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-delete"
                    color: Theme.lightPrimaryColor
                    //% "Remove"
                    text: qsTrId("actionBar.removeFromAlbum")
                    visible: albumId !== "" && !page.isLocal
                    onClicked: {
                        hapticFeedback.play()
                        //% "Removing from album"
                        removeRemorse.execute(qsTrId("notification.removingFromAlbum"), function() {
                            immichApi.removeAssetsFromAlbum(albumId, [assetId])
                        })
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-cloud-upload"
                    color: Theme.lightPrimaryColor
                    //% "Upload"
                    text: qsTrId("actionBar.upload")
                    visible: page.isLocal
                    onClicked: {
                        hapticFeedback.play()
                        immichApi.uploadAssets([page.currentPath])
                        //% "Uploading file"
                        notification.show(qsTrId("notification.uploadingFile"))
                    }
                }

                ActionBarButton {
                    iconSource: "image://theme/icon-m-delete"
                    color: Theme.lightPrimaryColor
                    //% "Delete"
                    text: qsTrId("actionBar.delete")
                    visible: page.isLocal
                    onClicked: {
                        hapticFeedback.play()
                        var path = page.currentPath
                        //% "Deleting file from device"
                        removeRemorse.execute(qsTrId("notification.deletingFile"), function() {
                            timelineModel.removeLocalFiles([path])
                        })
                    }
                }
            }
        }

        NotificationBanner {
            id: notification
            anchors.bottom: actionBar.top
            z: 10
        }
    }

    RemorsePopup {
        id: removeRemorse
    }

    Connections {
        target: albumAssets ? null : assetModel
        onBucketAssetsLoaded: {
            if (page.pendingNavigationIndex < 0) {
                return
            }
            var location = assetModel.getAssetLocation(page.pendingNavigationIndex)
            if (location && location.bucketIndex === bucketIndex) {
                var targetIndex = page.pendingNavigationIndex
                page.pendingNavigationIndex = -1
                page.navigateToAsset(targetIndex)
            }
        }
        onRenderLayoutChanged: {
            if (!page.isLocal && page.assetId !== "" && !albumAssets) {
                var i = assetModel.globalIndexForAssetId(page.assetId)
                if (i >= 0 && i !== page.currentIndex) page.currentIndex = i
            }
        }
        onRenderDataChanged: {
            if (!page.isLocal || page.currentIndex < 0) return
            var asset = assetModel.getAssetByAssetIndex(page.currentIndex)
            if (!asset || !asset.isLocal || asset.localPath !== page.currentPath) {
                if (page.currentIndex >= page.totalAssets) {
                    pageStack.pop()
                } else {
                    page.navigateToAsset(page.currentIndex)
                }
            }
        }
    }

    Component.onCompleted: {
        if (assetId === "" && currentIndex >= 0) {
            navigateToAsset(currentIndex)
        } else {
            immichApi.getAssetInfo(assetId)
        }
    }

    Connections {
        target: immichApi
        onAssetInfoReceived: {
            if (info.id === page.assetId) {
                assetInfo = info
                page.livePhotoVideoId = info.livePhotoVideoId || ""
                if (info.isFavorite !== undefined) page.isFavorite = info.isFavorite
            }
        }
        onFavoritesToggled: {
            if (assetIds.indexOf(assetId) > -1) {
                page.isFavorite = isFavorite
                notification.show(isFavorite ?
                     //% "Added asset to favorites"
                     qsTrId("notification.addedAssetToFavorites")
                     //% "Removed asset from favorites"
                     : qsTrId("notification.removedAssetFromFavorites"))
            }
        }
        onAssetDownloaded: {
            if (assetId === page.assetId) {
                //% "Downloaded to: %1"
                notification.show(qsTrId("notification.downloaded").arg(filePath))
            }
        }
        onAssetsRemovedFromAlbum: {
            if (albumId === page.albumId) {
                pageStack.pop()
            }
        }
        onAssetUploaded: {
            if (page.isLocal && filePath === page.currentPath) {
                //% "Uploaded"
                notification.show(qsTrId("notification.uploadedFile"))
            }
        }
        onUploadFailed: {
            if (page.isLocal && filePath === page.currentPath) {
                //% "Upload failed"
                notification.showError(qsTrId("notification.uploadFileFailed"))
            }
        }
    }
}
