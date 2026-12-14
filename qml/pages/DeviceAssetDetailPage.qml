import QtQuick 2.6
import Sailfish.Silica 1.0
import QtFeedback 5.0
import "../components"

Page {
    id: page

    // DeviceFolderModel instance and the index to start on
    property var model: null
    property int initialIndex: 0
    property int currentIndex: -1
    property int totalAssets: model ? model.count : 0

    property string currentPath: ""
    property string currentName: ""
    property bool currentIsVideo: false
    property bool currentBackedUp: false

    property alias controlsShown: viewer.controlsShown
    property alias notification: viewer.notification

    allowedOrientations: Orientation.All
    backNavigation: false
    backgroundColor: "transparent"

    ThemeEffect {
        id: hapticFeedback
        effect: ThemeEffect.Press
    }

    function getAssetSource(index) {
        if (!model || index < 0 || index >= totalAssets) return ""
        var item = model.get(index)
        if (!item || item.filePath === undefined) return ""
        return item.isVideo ? "image://localthumbnail/fit/" + item.filePath : "file://" + item.filePath
    }

    function updateCurrent() {
        if (!model || currentIndex < 0 || currentIndex >= totalAssets) return
        var item = model.get(currentIndex)
        if (!item || item.filePath === undefined) return
        currentPath = item.filePath
        currentName = item.fileName
        currentIsVideo = item.isVideo
        currentBackedUp = item.backupStatus === 1
    }

    function navigateToAsset(index) {
        if (!model || index < 0 || index >= totalAssets) return

        viewer.resetView()

        currentIndex = index
        updateCurrent()
        viewer.videoPlayer.active = currentIsVideo && page.status === PageStatus.Active
    }

    function activateIfReady() {
        if (page.status !== PageStatus.Active) return
        if (currentIndex < 0) {
            currentIndex = Math.max(0, Math.min(initialIndex, totalAssets - 1))
            updateCurrent()
        }
        if (currentIsVideo && !viewer.videoPlayer.active) {
            viewer.videoPlayer.active = true
        }
    }

    onStatusChanged: {
        if (status === PageStatus.Active) {
            activateIfReady()
        } else if (status === PageStatus.Deactivating && currentIsVideo) {
            viewer.videoPlayer.pause()
        }
    }

    Component.onCompleted: activateIfReady()

    AssetViewer {
        id: viewer

        //% "Release to close"
        releaseText: qsTrId("assetDetailPage.releaseToClose")
        //% "Drag to close"
        dragText: qsTrId("assetDetailPage.dragToClose")

        peekAssetInfo: page.currentPath ? assetDatabase.localAssetInfo(page.currentPath) : null
        peekAssetId: ""

        sourceForIndex: page.getAssetSource
        swipeIndex: page.currentIndex
        swipeCount: page.totalAssets

        mainSourceSizeWidth: page.width
        mainSourceSizeHeight: page.height
        mainSource: page.currentIsVideo ? "" : (page.currentPath ? "file://" + page.currentPath : "")
        //% "Failed to load image"
        errorText: qsTrId("deviceAssetDetailPage.failed")

        enableZoom: !page.currentIsVideo
        isVideo: page.currentIsVideo

        videoVisible: page.currentIsVideo
        videoFilePath: page.currentIsVideo ? page.currentPath : ""
        videoPosterSource: page.currentIsVideo && page.currentPath ? "image://localthumbnail/fit/" + page.currentPath : ""
        videoControlsBottomMargin: viewer.actionBarHeight

        onPrevRequested: page.navigateToAsset(page.currentIndex - 1)
        onNextRequested: page.navigateToAsset(page.currentIndex + 1)
        onDismissRequested: pageStack.pop()
        onInfoRequested: {
            pageStack.push(Qt.resolvedUrl("DeviceAssetInfoPage.qml"), {
                filePath: page.currentPath,
                backedUp: page.currentBackedUp
            })
        }

        extraContent: Component {
        // Backed-up indicator
        Label {
            anchors {
                bottom: parent.bottom
                horizontalCenter: parent.horizontalCenter
                bottomMargin: viewer.actionBarHeight + Theme.paddingMedium
            }
            visible: page.currentBackedUp
            //% "Backed up"
            text: qsTrId("deviceAssetDetailPage.backedUp")
            color: Theme.lightPrimaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
            opacity: (viewer.controlsShown && !viewer.draggingVertical) ? 1.0 : 0.0
            Behavior on opacity { FadeAnimation { duration: 200 } }
        }
        }

        actions: ActionBarButton {
            iconSource: "image://theme/icon-m-cloud-upload"
            color: Theme.lightPrimaryColor
            //% "Upload"
            text: qsTrId("actionBar.upload")
            enabled: !page.currentBackedUp
            opacity: enabled ? 1.0 : 0.4
            onClicked: {
                hapticFeedback.play()
                immichApi.uploadAssets([page.currentPath])
                //% "Uploading file"
                notification.show(qsTrId("notification.uploadingFile"))
            }
        }

        actions: ActionBarButton {
            iconSource: "image://theme/icon-m-delete"
            color: Theme.lightPrimaryColor
            //% "Delete"
            text: qsTrId("actionBar.delete")
            onClicked: {
                hapticFeedback.play()
                var path = page.currentPath
                //% "Deleting file from device"
                deleteRemorse.execute(qsTrId("notification.deletingFile"), function() {
                    if (page.model) page.model.removeLocalFiles([path])
                    pageStack.pop()
                })
            }
        }
    }

    RemorsePopup {
        id: deleteRemorse
    }

    Connections {
        target: page.model
        onEntryChanged: {
            if (index === page.currentIndex) page.updateCurrent()
        }
    }

    Connections {
        target: immichApi
        onAssetUploaded: {
            if (filePath === page.currentPath) {
                page.currentBackedUp = true
                //% "Uploaded"
                notification.show(qsTrId("notification.uploadedFile"))
            }
        }
        onUploadFailed: {
            if (filePath === page.currentPath) {
                //% "Upload failed"
                notification.showError(qsTrId("notification.uploadFileFailed"))
            }
        }
    }
}
