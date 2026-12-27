import QtQuick 2.6
import Sailfish.Silica 1.0
import QtFeedback 5.0
import "../components"

Page {
    id: page

    property string stackId
    property string primaryAssetId
    property bool primaryIsFavorite: false
    property string primaryThumbhash: ""
    property int timelineAssetIndex: -1
    property var assetModel: timelineModel

    property var assets: []
    property int currentIndex: 0
    property bool stackLoaded: false
    property bool isFavorite: false
    property var assetInfo: null
    property int totalTimelineAssets: assetModel ? assetModel.totalCount : 0
    property int pendingTimelineIndex: -1

    property var currentAsset: (assets && currentIndex >= 0 && currentIndex < assets.length) ? assets[currentIndex] : null
    property bool currentIsVideo: currentAsset ? (currentAsset.type === "VIDEO") : false
    property string currentLivePhotoVideoId: (currentAsset && currentAsset.livePhotoVideoId) ? currentAsset.livePhotoVideoId : ""
    property bool motionPlaying: false
    property bool motionAvailable: settingsManager.motionPhotosEnabled && currentLivePhotoVideoId !== "" && !currentIsVideo

    property alias controlsShown: viewer.controlsShown
    property alias notification: viewer.notification

    ThemeEffect {
        id: hapticFeedback
        effect: ThemeEffect.Press
    }

    function getCurrentAsset() {
        if (!assets || assets.length === 0 || currentIndex < 0 || currentIndex >= assets.length) return null
        return assets[currentIndex]
    }

    // Switch within the stack (thumbnail strip tap)
    function switchTo(newIndex) {
        if (!assets || assets.length === 0) return
        if (newIndex < 0 || newIndex >= assets.length) return

        viewer.resetView()
        motionPlaying = false

        viewer.transitionCover.source = viewer.mainImage.source
        viewer.transitionCover.visible = true
        currentIndex = newIndex
        assetInfo = null
        var asset = assets[newIndex]
        if (asset) {
            if (asset.type === "VIDEO") {
                viewer.mainImage.source = ""
                viewer.videoPlayer.active = true
            } else {
                viewer.videoPlayer.active = false
                viewer.mainImage.source = asset.id ? "image://immich/detail/" + asset.id : ""
            }
            immichApi.getAssetInfo(asset.id)
        }
    }

    // Get timeline asset thumbnail for prev/next peek
    function getTimelineAssetSource(index) {
        if (index < 0 || index >= totalTimelineAssets) return ""
        var asset = assetModel ? assetModel.getAssetByAssetIndex(index) : null
        if (!asset || !asset.id) return ""
        if (asset.isLocal) {
            return asset.type === "VIDEO" ? "image://localthumbnail/fit/" + asset.localPath : "file://" + asset.localPath
        }
        return "image://immich/detail/" + asset.id
    }

    // Navigate to a different timeline asset (swipe left/right)
    function navigateToTimelineAsset(newTimelineIndex) {
        if (newTimelineIndex < 0 || newTimelineIndex >= totalTimelineAssets) return

        var asset = assetModel.getAssetByAssetIndex(newTimelineIndex)
        // Local file
        if (asset && asset.isLocal) {
            pageStack.replace(Qt.resolvedUrl("AssetDetailPage.qml"), {
                "assetId": "",
                "currentIndex": newTimelineIndex,
                "assetModel": page.assetModel,
                "controlsShown": page.controlsShown
            }, PageStackAction.Immediate)
            return
        }
        if (!asset || !asset.id) {
            var location = assetModel.getAssetLocation(newTimelineIndex)
            if (location && location.bucketIndex !== undefined && location.bucketIndex >= 0) {
                pendingTimelineIndex = newTimelineIndex
                assetModel.requestBucketLoad(location.bucketIndex)
            }
            return
        }
        if (!asset || !asset.id) return

        if (asset.stackId && asset.stackId !== "") {
            // Stack
            pageStack.replace(Qt.resolvedUrl("StackDetailPage.qml"), {
                "stackId": asset.stackId,
                "primaryAssetId": asset.id,
                "primaryIsFavorite": asset.isFavorite || false,
                "primaryThumbhash": asset.thumbhash || "",
                "timelineAssetIndex": newTimelineIndex,
                "assetModel": page.assetModel,
                "controlsShown": page.controlsShown
            }, PageStackAction.Immediate)
        } else {
            // Regular asset
            pageStack.replace(Qt.resolvedUrl("AssetDetailPage.qml"), {
                "assetId": asset.id,
                "isFavorite": asset.isFavorite || false,
                "isVideo": asset.type === "VIDEO",
                "thumbhash": asset.thumbhash || "",
                "currentIndex": newTimelineIndex,
                "assetModel": page.assetModel,
                "controlsShown": page.controlsShown
            }, PageStackAction.Immediate)
        }
    }

    backNavigation: false
    backgroundColor: "transparent"

    onStatusChanged: {
        if (status === PageStatus.Deactivating && (currentIsVideo || motionPlaying)) viewer.videoPlayer.pause()
    }

    AssetViewer {
        id: viewer

        //% "Release to close"
        releaseText: qsTrId("stackDetailPage.releaseToClose")
        //% "Drag to close"
        dragText: qsTrId("stackDetailPage.dragToClose")

        peekAssetInfo: (page.assetInfo && page.currentAsset && page.assetInfo.id === page.currentAsset.id) ? page.assetInfo : page.currentAsset

        sourceForIndex: page.getTimelineAssetSource
        swipeIndex: page.timelineAssetIndex
        swipeCount: page.totalTimelineAssets

        mainSource: page.primaryAssetId ? "image://immich/detail/" + page.primaryAssetId : ""
        thumbhashSource: {
            var asset = page.getCurrentAsset()
            if (asset && asset.thumbhash) return "image://thumbhash/" + asset.thumbhash
            if (page.primaryThumbhash) return "image://thumbhash/" + page.primaryThumbhash
            return ""
        }

        enableZoom: !page.currentIsVideo && !page.motionPlaying
        isVideo: page.currentIsVideo
        backButtonVisible: false

        videoVisible: page.currentIsVideo || page.motionPlaying
        videoId: page.currentIsVideo && page.currentAsset ? page.currentAsset.id : (page.motionPlaying ? page.currentLivePhotoVideoId : "")
        videoThumbhash: page.currentAsset && page.currentAsset.thumbhash ? page.currentAsset.thumbhash : page.primaryThumbhash
        videoPosterSource: page.currentAsset && page.currentAsset.id ? "image://immich/detail/" + page.currentAsset.id : ""
        videoControlsEnabled: !page.motionPlaying
        videoControlsBottomMargin: viewer.bottomItem ? viewer.bottomItem.height : 0

        onVideoFinished: {
            if (page.motionPlaying) {
                page.motionPlaying = false
                videoPlayer.active = false
            }
        }
        onVideoPlaybackFailed: {
            if (page.motionPlaying) {
                page.motionPlaying = false
                videoPlayer.active = false
                //% "Failed to play motion photo"
                notification.showError(qsTrId("notification.motionPhotoFailed"))
            }
        }

        onPrevRequested: page.navigateToTimelineAsset(page.timelineAssetIndex - 1)
        onNextRequested: page.navigateToTimelineAsset(page.timelineAssetIndex + 1)
        onDismissRequested: pageStack.pop()
        onInfoRequested: {
            var asset = page.getCurrentAsset()
            if (asset && asset.id) {
                pageStack.push(Qt.resolvedUrl("AssetInfoPage.qml"), {
                    assetId: asset.id,
                    assetInfo: page.assetInfo
                })
            }
        }

        extraContent: Component {
            Item {
                // Loading overlay for stack data
                LoadingIndicator {
                    anchors.centerIn: parent
                    loading: !page.stackLoaded
                }

                // Top bar: back
                Item {
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                    }
                    height: Theme.itemSizeMedium
                    visible: opacity > 0
                    opacity: (viewer.controlsShown && !viewer.zoomed && !viewer.draggingVertical && page.stackLoaded) ? 1.0 : 0.0
                    Behavior on opacity { FadeAnimation { duration: 200 } }

                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.rgba("black", 0.6) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    // Back button (top-right)
                    IconButton {
                        anchors {
                            top: parent.top
                            right: parent.right
                            topMargin: Theme.paddingLarge
                            rightMargin: Theme.horizontalPageMargin
                        }
                        icon.source: "image://theme/icon-m-reset"
                        icon.color: Theme.lightPrimaryColor
                        onClicked: pageStack.pop()
                    }
                }
            }
        }

        bottomContent: Component {
            // Bottom panel: counter, thumbnails, action bar
            Item {
                anchors {
                    bottom: parent.bottom
                    left: parent.left
                    right: parent.right
                }
                height: bottomColumn.height
                visible: opacity > 0
                opacity: (viewer.controlsShown && !viewer.zoomed && !viewer.draggingVertical && page.stackLoaded) ? 1.0 : 0.0
                Behavior on opacity { FadeAnimation { duration: 200 } }

                Rectangle {
                    anchors.fill: parent
                    color: Theme.rgba("black", 0.6)
                }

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

                Column {
                    id: bottomColumn
                    width: parent.width
                    spacing: Theme.paddingSmall

                    // Asset counter
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        topPadding: Theme.paddingMedium
                        text: page.assets.length > 0 ? page.currentIndex + 1 + " / " + page.assets.length : ""
                        color: Theme.lightSecondaryColor
                        font.pixelSize: Theme.fontSizeSmall
                    }

                    // Thumbnail strip
                    SilicaListView {
                        id: thumbnailStrip

                        readonly property real fullContentWidth: count > 0 ? count * Theme.itemSizeMedium + (count - 1) * spacing + leftMargin + rightMargin : 0

                        width: Math.min(parent.width, fullContentWidth)
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: Theme.itemSizeMedium
                        orientation: ListView.Horizontal
                        clip: true
                        spacing: Theme.paddingSmall
                        leftMargin: Theme.horizontalPageMargin
                        rightMargin: Theme.horizontalPageMargin

                        model: page.assets ? page.assets.length : 0
                        currentIndex: page.currentIndex
                        highlightRangeMode: ListView.ApplyRange
                        preferredHighlightBegin: 0
                        preferredHighlightEnd: width
                        highlightMoveDuration: 200

                        delegate: BackgroundItem {
                            width: Theme.itemSizeMedium
                            height: Theme.itemSizeMedium
                            highlighted: index === page.currentIndex

                            Image {
                                id: stripThumbhash
                                anchors.fill: parent
                                anchors.margins: 2
                                fillMode: Image.PreserveAspectCrop
                                source: (page.assets && page.assets[index] && page.assets[index].thumbhash) ? "image://thumbhash/" + page.assets[index].thumbhash : ""
                                visible: stripThumbnail.status !== Image.Ready
                                asynchronous: false
                                smooth: true
                                cache: true
                            }

                            Image {
                                id: stripThumbnail
                                anchors.fill: parent
                                anchors.margins: 2
                                source: (page.assets && page.assets[index] && page.assets[index].id) ? "image://immich/thumbnail/" + page.assets[index].id : ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 128
                                sourceSize.height: 128

                                Rectangle {
                                    anchors.fill: parent
                                    color: "transparent"
                                    border.width: index === page.currentIndex ? 3 : 0
                                    border.color: Theme.highlightColor
                                }
                            }

                            onClicked: {
                                page.switchTo(index)
                            }
                        }

                        HorizontalScrollDecorator {}
                    }

                    // Action bar
                    ActionButtonRow {
                        width: parent.width

                        // Favorite
                        ActionBarButton {
                            iconSource: page.isFavorite ? "image://theme/icon-m-favorite-selected" : "image://theme/icon-m-favorite"
                            color: Theme.lightPrimaryColor
                            text: page.isFavorite
                                //% "Unfavorite"
                                ? qsTrId("actionBar.unfavorite")
                                //% "Favorite"
                                : qsTrId("actionBar.favorite")
                            onClicked: {
                                hapticFeedback.play()
                                immichApi.toggleFavorite([page.primaryAssetId], !page.isFavorite)
                            }
                        }

                        // Download
                        ActionBarButton {
                            iconSource: "image://theme/icon-m-cloud-download"
                            color: Theme.lightPrimaryColor
                            //% "Download"
                            text: qsTrId("actionBar.download")
                            onClicked: {
                                hapticFeedback.play()
                                var asset = page.getCurrentAsset()
                                if (asset) {
                                    immichApi.downloadAsset(asset.id)
                                    //% "Downloading"
                                    notification.show(qsTrId("notification.downloading"))
                                }
                            }
                        }

                        // Share
                        ActionBarButton {
                            iconSource: "image://theme/icon-m-share"
                            color: Theme.lightPrimaryColor
                            //% "Share"
                            text: qsTrId("actionBar.share")
                            onClicked: {
                                var asset = page.getCurrentAsset()
                                if (asset) {
                                    pageStack.push(Qt.resolvedUrl("SharePage.qml"), {
                                        shareType: "INDIVIDUAL",
                                        assetIds: [asset.id]
                                    })
                                }
                            }
                        }

                        // Search similar
                        ActionBarButton {
                            iconSource: "image://theme/icon-m-search"
                            color: Theme.lightPrimaryColor
                            //% "Similar"
                            text: qsTrId("actionBar.similar")
                            onClicked: {
                                var asset = page.getCurrentAsset()
                                if (asset) {
                                    pageStack.push(Qt.resolvedUrl("SearchResultsPage.qml"), {
                                        smartSearchAssetId: asset.id
                                    })
                                }
                            }
                        }

                        // Motion photo play
                        ActionBarButton {
                            iconSource: "image://theme/icon-m-video"
                            color: Theme.lightPrimaryColor
                            active: page.motionPlaying
                            //% "Motion"
                            text: qsTrId("actionBar.motion")
                            visible: page.motionAvailable
                            onClicked: {
                                if (!page.motionPlaying) {
                                    hapticFeedback.play()
                                    page.motionPlaying = true
                                    viewer.videoPlayer.active = true
                                }
                            }
                        }

                        // Show in timeline
                        ActionBarButton {
                            iconSource: "image://theme/icon-m-whereami"
                            color: Theme.lightPrimaryColor
                            //% "Timeline"
                            text: qsTrId("actionBar.timeline")
                            onClicked: {
                                var asset = page.getCurrentAsset()
                                if (asset) {
                                    pageStack.pop(pageStack.find(function(p) {
                                        return p.objectName === "timelinePage"
                                    }))
                                    timelineModel.scrollToAsset(asset.id)
                                }
                            }
                        }

                        // Unstack
                        ActionBarButton {
                            iconSource: "image://theme/icon-m-levels"
                            color: Theme.lightPrimaryColor
                            //% "Unstack"
                            text: qsTrId("actionBar.unstack")
                            onClicked: {
                                hapticFeedback.play()
                                //% "Unstacking"
                                unstackRemorse.execute(qsTrId("notification.unstacking"), function() {
                                    immichApi.deleteStack(page.stackId)
                                })
                            }
                        }
                    }
                }
            }
        }
    }

    RemorsePopup {
        id: unstackRemorse
    }

    Connections {
        target: assetModel
        onRenderLayoutChanged: {
            if (page.primaryAssetId !== "") {
                var i = assetModel.globalIndexForAssetId(page.primaryAssetId)
                if (i >= 0 && i !== page.timelineAssetIndex) page.timelineAssetIndex = i
            }
        }
        onBucketAssetsLoaded: {
            if (page.pendingTimelineIndex < 0) return
            var location = assetModel.getAssetLocation(page.pendingTimelineIndex)
            if (location && location.bucketIndex === bucketIndex) {
                var targetIndex = page.pendingTimelineIndex
                page.pendingTimelineIndex = -1
                page.navigateToTimelineAsset(targetIndex)
            }
        }
    }

    Component.onCompleted: {
        isFavorite = primaryIsFavorite
        immichApi.getStack(stackId)
    }

    Connections {
        target: immichApi
        onStackReceived: {
            if (stackId === page.stackId) {
                page.assets = assets
                page.stackLoaded = true
                if (assets.length > 0) {
                    // Find the primary asset index
                    for (var i = 0; i < assets.length; i++) {
                        if (assets[i].id === page.primaryAssetId) {
                            page.currentIndex = i
                            page.isFavorite = assets[i].isFavorite || false
                            break
                        }
                    }
                    // Load detail image or video for current asset
                    var current = page.getCurrentAsset()
                    if (current) {
                        if (current.type === "VIDEO") {
                            viewer.mainImage.source = ""
                            viewer.videoPlayer.active = true
                        } else {
                            viewer.mainImage.source = "image://immich/detail/" + current.id
                        }
                        immichApi.getAssetInfo(current.id)
                    }
                }
            }
        }
        onAssetInfoReceived: {
            var current = page.getCurrentAsset()
            if (current && info.id === current.id) {
                page.assetInfo = info
            }
            if (info.id === page.primaryAssetId && info.isFavorite !== undefined) {
                page.isFavorite = info.isFavorite
            }
        }
        onFavoritesToggled: {
            if (assetIds.indexOf(page.primaryAssetId) > -1) {
                page.isFavorite = isFavorite
                notification.show(isFavorite ?
                    //% "Added to favorites"
                    qsTrId("notification.addedToFavorites")
                    //% "Removed from favorites"
                    : qsTrId("notification.removedFromFavorites"))
            }
        }
        onAssetDownloaded: {
            var current = page.getCurrentAsset()
            if (current && assetId === current.id) {
                //% "Downloaded to: %1"
                notification.show(qsTrId("notification.downloaded").arg(filePath))
            }
        }
        onStackDeleted: {
            if (stackId === page.stackId) {
                pageStack.pop()
            }
        }
    }
}
