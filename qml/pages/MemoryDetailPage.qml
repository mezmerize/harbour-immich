import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

Page {
    id: page

    property string memoryTitle: ""
    property int birthYear: 0
    property string memoryId: ""
    property bool memoryIsSaved: false
    property var assets: []
    property int currentIndex: 0
    property bool slideshowRunning: false

    property var currentAsset: (assets && currentIndex >= 0 && currentIndex < assets.length) ? assets[currentIndex] : null
    property var assetInfo: null
    property bool currentIsVideo: currentAsset ? (currentAsset.type === "VIDEO") : false
    property string currentLivePhotoVideoId: (currentAsset && currentAsset.livePhotoVideoId) ? currentAsset.livePhotoVideoId : ""
    property bool motionPlaying: false
    property bool motionAvailable: settingsManager.motionPhotosEnabled && currentLivePhotoVideoId !== "" && !currentIsVideo

    property bool showingA: true
    property bool crossfading: false

    // Horizontal slide state (for prev/next peek)
    property real slideOffset: 0

    // Vertical drag-to-dismiss state
    property real dragOffsetY: 0
    property bool draggingVertical: false
    property real dismissThreshold: page.height * 0.2
    property real dragOpacity: draggingVertical ? Math.max(0.2, 1.0 - Math.abs(dragOffsetY) / (page.height * 0.5)) : 1.0
    property bool controlsShown: true

    function getMemoryAssetSource(index) {
        if (!assets || assets.length < 2) return ""
        var wrapped = ((index % assets.length) + assets.length) % assets.length
        return assets[wrapped] && assets[wrapped].id ? "image://immich/detail/" + assets[wrapped].id : ""
    }

    function crossfadeTo(newIndex) {
        if (!assets || assets.length === 0) return
        motionPlaying = false
        if (assets[newIndex] && assets[newIndex].type === "VIDEO") {
            slideshowRunning = false
            switchTo(newIndex)
            return
        }
        videoPlayer.active = false
        var newSource = "image://immich/detail/" + assets[newIndex].id
        if (showingA) {
            slideshowImageB.source = newSource
            crossfadeToB.start()
        } else {
            slideshowImageA.source = newSource
            crossfadeToA.start()
        }
        currentIndex = newIndex
        showingA = !showingA
        requestInfo()
    }

    function switchTo(newIndex) {
        if (!assets || assets.length === 0) return
        motionPlaying = false
        crossfadeToA.stop()
        crossfadeToB.stop()
        currentIndex = newIndex
        if (assets[newIndex] && assets[newIndex].type === "VIDEO") {
            videoPlayer.active = true
            return
        }
        videoPlayer.active = false
        var newSource = "image://immich/detail/" + assets[newIndex].id
        slideshowImageA.source = newSource
        slideshowImageA.opacity = 1
        slideshowImageB.opacity = 0
        slideshowImageB.source = ""
        showingA = true
        currentIndex = newIndex
        requestInfo()
    }

    function requestInfo() {
        assetInfo = null
        if (currentAsset && currentAsset.id && memoryId === page.memoryId) {
            immichApi.getAssetInfo(currentAsset.id)
        }
    }

    Timer {
        id: slideshowTimer
        interval: 3000
        repeat: true
        running: slideshowRunning && page.status === PageStatus.Active
        onTriggered: {
            if (assets && assets.length > 1) {
                crossfadeTo((currentIndex + 1) % assets.length)
            }
        }
    }

    backNavigation: false
    backgroundColor: "transparent"

    onStatusChanged: {
        if (status === PageStatus.Active && currentIsVideo && !videoPlayer.active) {
            videoPlayer.active = true
        } else if (status === PageStatus.Deactivating && (currentIsVideo || motionPlaying)) {
            videoPlayer.pause()
        }
    }

    Component.onCompleted: requestInfo()

    Connections {
        target: immichApi
        onMemoryUpdated: {
            if (memoryId === page.memoryId) page.memoryIsSaved = isSaved
        }
        onAssetInfoReceived: {
            if (page.currentAsset && info.id === page.currentAsset.id) page.assetInfo = info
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
        releaseText: qsTrId("memoryDetailPage.releaseToClose")
        //% "Drag to close"
        dragText: qsTrId("memoryDetailPage.dragToClose")
        z: -1
    }

    AssetInfoPeek {
        dragOffsetY: page.dragOffsetY
        openThreshold: page.dismissThreshold
        assetInfo: (page.assetInfo && page.currentAsset && page.assetInfo.id === page.currentAsset.id) ? page.assetInfo : page.currentAsset
    }

    // Main content container - moves vertically during drag-to-dismiss
    Item {
        id: contentContainer
        anchors.fill: parent
        opacity: dragOpacity
        transform: Translate { y: dragOffsetY }

        // Main slideshow view with prev/current/next for horizontal peek
        Item {
            id: slideshowContainer
            width: page.width
            height: page.height
            clip: true

            // Previous asset (left of current)
            Image {
                id: prevImage
                x: -page.width + slideOffset
                width: page.width
                height: page.height
                fillMode: Image.PreserveAspectFit
                source: getMemoryAssetSource(currentIndex - 1)
                asynchronous: true
                cache: true
            }

            // Thumbhash placeholder
            Image {
                id: mainThumbhash
                x: slideOffset
                width: page.width
                height: page.height
                fillMode: Image.PreserveAspectFit
                source: (assets && assets.length > 0 && assets[currentIndex] && assets[currentIndex].thumbhash) ? "image://thumbhash/" + assets[currentIndex].thumbhash : ""
                visible: !crossfading && (showingA ? slideshowImageA.status : slideshowImageB.status) !== Image.Ready
                asynchronous: false
                smooth: true
                cache: true
            }

            // Current image container
            Item {
                id: currentImageContainer
                x: slideOffset
                width: page.width
                height: page.height

                // Slideshow image A
                Image {
                    id: slideshowImageA
                    width: page.width
                    height: page.height
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    opacity: 1
                    onStatusChanged: {
                        if (status === Image.Ready && memoryTransitionCover.visible) {
                            memoryTransitionCover.visible = false
                            memoryTransitionCover.source = ""
                        }
                    }
                    source: (assets && assets.length > 0 && assets[0] && assets[0].type !== "VIDEO") ? "image://immich/detail/" + assets[0].id : ""
                }

                // Slideshow image B (for crossfade)
                Image {
                    id: slideshowImageB
                    width: page.width
                    height: page.height
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    opacity: 0
                    source: ""
                }
            }

            // Next asset (right of current)
            Image {
                id: nextImage
                x: page.width + slideOffset
                width: page.width
                height: page.height
                fillMode: Image.PreserveAspectFit
                source: getMemoryAssetSource(currentIndex + 1)
                asynchronous: true
                cache: true
            }

            // Transition cover to prevent flash during asset switch
            Image {
                id: memoryTransitionCover
                width: page.width
                height: page.height
                fillMode: Image.PreserveAspectFit
                visible: false
                asynchronous: false
                cache: true
                z: 2
            }

            // Crossfade A -> B
            ParallelAnimation {
                id: crossfadeToB
                onStarted: crossfading = true
                onStopped: crossfading = false
                NumberAnimation { target: slideshowImageA; property: "opacity"; to: 0; duration: 1000; easing.type: Easing.InOutQuad }
                NumberAnimation { target: slideshowImageB; property: "opacity"; to: 1; duration: 1000; easing.type: Easing.InOutQuad }
            }

            // Crossfade B -> A
            ParallelAnimation {
                id: crossfadeToA
                onStarted: crossfading = true
                onStopped: crossfading = false
                NumberAnimation { target: slideshowImageA; property: "opacity"; to: 1; duration: 1000; easing.type: Easing.InOutQuad }
                NumberAnimation { target: slideshowImageB; property: "opacity"; to: 0; duration: 1000; easing.type: Easing.InOutQuad }
            }

            LoadingIndicator {
                anchors.centerIn: parent
                loading: slideshowImageA.status === Image.Loading && slideshowImageB.status === Image.Loading
                indicatorSize: Theme.iconSizeMedium
            }

            ZoomSwipeArea {
                anchors.fill: parent
                stateTarget: page
                imageTarget: showingA ? slideshowImageA : slideshowImageB
                viewportWidth: page.width
                viewportHeight: page.height
                currentIndex: page.currentIndex
                totalCount: page.assets ? page.assets.length : 0
                enableZoom: false
                wrapAround: page.assets ? page.assets.length > 1 : false
                onTapped: {
                    if (page.currentIsVideo) {
                        videoPlayer.toggleControls()
                    } else {
                        page.controlsShown = !page.controlsShown
                    }
                }
                onPrevRequested: {
                    memoryTransitionCover.source = prevImage.source
                    memoryTransitionCover.visible = true
                    slideshowRunning = false
                    page.switchTo(((page.currentIndex - 1) % page.assets.length + page.assets.length) % page.assets.length)
                }
                onNextRequested: {
                    memoryTransitionCover.source = nextImage.source
                    memoryTransitionCover.visible = true
                    slideshowRunning = false
                    page.switchTo((page.currentIndex + 1) % page.assets.length)
                }
                onDismissRequested: pageStack.pop()
                onInfoRequested: {
                    var asset = currentAsset
                    if (!asset || !asset.id) return
                    slideshowRunning = false
                    pageStack.push(Qt.resolvedUrl("AssetInfoPage.qml"), {
                        assetId: asset.id,
                        assetInfo: (page.assetInfo && page.assetInfo.id === asset.id) ? page.assetInfo : asset
                    })
                }
            }
        }

        VideoPlayer {
            id: videoPlayer
            x: slideOffset
            width: page.width
            height: page.height
            z: 2
            visible: page.currentIsVideo || page.motionPlaying
            videoId: page.currentIsVideo && page.currentAsset ? page.currentAsset.id : (page.motionPlaying ? page.currentLivePhotoVideoId : "")
            thumbhash: page.currentAsset && page.currentAsset.thumbhash ? page.currentAsset.thumbhash : ""
            posterSource: page.currentAsset && page.currentAsset.id ? "image://immich/detail/" + page.currentAsset.id : ""
            controlsEnabled: !page.motionPlaying
            controlsBottomMargin: bottomPanel.height
            onLoaded: {
                if (memoryTransitionCover.visible) {
                    memoryTransitionCover.visible = false
                    memoryTransitionCover.source = ""
                }
            }
            onControlsVisibleChanged: {
                if (page.currentIsVideo) page.controlsShown = controlsVisible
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

        // Title overlay (top)
        Item {
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: titleLabel.height + (ageLabel.visible ? ageLabel.height : 0) + Theme.paddingLarge * 2
            visible: opacity > 0
            opacity: (controlsShown && !draggingVertical) ? 1.0 : 0.0
            Behavior on opacity { FadeAnimation { duration: 200 } }
            z: 10

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.rgba("black", 0.6) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            Label {
                id: titleLabel
                anchors {
                    left: parent.left
                    right: backButton.left
                    top: parent.top
                    leftMargin: Theme.horizontalPageMargin
                    rightMargin: Theme.paddingMedium
                    topMargin: Theme.paddingLarge
                }
                text: memoryTitle
                color: Theme.lightPrimaryColor
                font.pixelSize: Theme.fontSizeLarge
                truncationMode: TruncationMode.Fade
            }

            Label {
                id: ageLabel
                anchors {
                    left: titleLabel.left
                    right: titleLabel.right
                    top: titleLabel.bottom
                }

                property int age: page.birthYear > 0 && page.currentAsset && page.currentAsset.localDateTime ? parseInt(page.currentAsset.localDateTime.substring(0, 4)) - page.birthYear : -1

                visible: age >= 0
                //% "%1 years old"
                text: qsTrId("memoryDetailPage.birthdayAge").arg(age)
                color: Theme.lightPrimaryColor
                font.pixelSize: Theme.fontSizeSmall
                truncationMode: TruncationMode.Fade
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
                onClicked: pageStack.pop()
            }
        }

        // Bottom panel: counter, thumbnails, action bar
        Item {
            id: bottomPanel
            anchors {
                bottom: parent.bottom
                left: parent.left
                right: parent.right
            }
            height: bottomColumn.height
            visible: opacity > 0
            opacity: (controlsShown && !draggingVertical) ? 1.0 : 0.0
            Behavior on opacity { FadeAnimation { duration: 200 } }
            z: 10

            Rectangle {
                anchors.fill: parent
                color: Theme.rgba("black", 0.6)
            }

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

            Column {
                id: bottomColumn
                width: parent.width
                spacing: Theme.paddingSmall

                // Asset counter
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    topPadding: Theme.paddingMedium
                    text: assets && assets.length > 0 ? currentIndex + 1 + " / " + assets.length : ""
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

                    model: assets ? assets.length : 0
                    currentIndex: page.currentIndex
                    highlightRangeMode: ListView.ApplyRange
                    preferredHighlightBegin: 0
                    preferredHighlightEnd: width
                    highlightMoveDuration: 200

                    delegate: BackgroundItem {
                        width: Theme.itemSizeMedium
                        height: Theme.itemSizeMedium
                        highlighted: index === currentIndex

                        Image {
                            id: stripThumbhash
                            anchors.fill: parent
                            anchors.margins: 2
                            fillMode: Image.PreserveAspectCrop
                            source: (assets && assets[index] && assets[index].thumbhash) ? "image://thumbhash/" + assets[index].thumbhash : ""
                            visible: stripThumbnail.status !== Image.Ready
                            asynchronous: false
                            smooth: true
                            cache: true
                        }

                        Image {
                            id: stripThumbnail
                            anchors.fill: parent
                            anchors.margins: 2
                            source: (assets && assets[index]) ? "image://immich/thumbnail/" + assets[index].id : ""
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 128
                            sourceSize.height: 128

                            Rectangle {
                                anchors.fill: parent
                                color: "transparent"
                                border.width: index === currentIndex ? 3 : 0
                                border.color: Theme.highlightColor
                            }
                        }

                        onClicked: {
                            slideshowRunning = false
                            switchTo(index)
                        }
                    }

                    HorizontalScrollDecorator {}
                }

                // Action bar
                ActionButtonRow {
                    id: actionRow
                    width: parent.width

                    ActionBarButton {
                        iconSource: slideshowRunning ? "image://theme/icon-m-pause" : "image://theme/icon-m-play"
                        color: Theme.lightPrimaryColor
                        text: slideshowRunning
                            //% "Pause"
                            ? qsTrId("actionBar.pause")
                            //% "Play"
                            : qsTrId("actionBar.play")
                        visible: assets && assets.length > 1
                        onClicked: slideshowRunning = !slideshowRunning
                    }

                    ActionBarButton {
                        iconSource: page.memoryIsSaved ? "image://theme/icon-m-favorite-selected" : "image://theme/icon-m-favorite"
                        color: Theme.lightPrimaryColor
                        text: page.memoryIsSaved
                            //% "Unfavorite"
                            ? qsTrId("actionBar.unfavorite")
                            //% "Favorite"
                            : qsTrId("actionBar.favorite")
                        onClicked: {
                            page.memoryIsSaved = !page.memoryIsSaved
                            immichApi.updateMemory(page.memoryId, { "isSaved": page.memoryIsSaved })
                        }
                    }

                    ActionBarButton {
                        iconSource: "image://theme/icon-m-search"
                        color: Theme.lightPrimaryColor
                        //% "Similar"
                        text: qsTrId("actionBar.similar")
                        enabled: assets && assets.length > 0 && assets[currentIndex]
                        onClicked: {
                            var asset = assets[currentIndex]
                            if (asset && asset.id) {
                                pageStack.push(Qt.resolvedUrl("SearchResultsPage.qml"), {
                                    smartSearchAssetId: asset.id
                                })
                            }
                        }
                    }

                    ActionBarButton {
                        iconSource: "image://theme/icon-m-video"
                        color: Theme.lightPrimaryColor
                        active: page.motionPlaying
                        //% "Motion"
                        text: qsTrId("actionBar.motion")
                        visible: page.motionAvailable
                        onClicked: {
                            if (!page.motionPlaying) {
                                page.slideshowRunning = false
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
                        enabled: assets && assets.length > 0 && assets[currentIndex]
                        onClicked: {
                            var asset = assets[currentIndex]
                            if (asset && asset.id) {
                                pageStack.pop(pageStack.find(function(p) {
                                    return p.objectName === "timelinePage"
                                }))
                                timelineModel.scrollToAsset(asset.id)
                            }
                        }
                    }
                }
            }
        }

        NotificationBanner {
            id: notification
            anchors.bottom: bottomPanel.top
            z: 10
        }
    }
}
