import QtQuick 2.6
import Sailfish.Silica 1.0
import harbour.immich.models 1.0
import "TimelineHelper.js" as TimelineHelper

Page {
    id: page

    // Model setup
    property string contextId: ""
    property var baseQueryParams: ({})
    property alias model: timelineModel
    property var refreshHook: null
    property bool externalLoading: false
    readonly property bool effectiveLoading: externalLoading || model.loading
    readonly property var heroAssetIds: model.heroAssetIds
    property bool autoRefresh: true

    // Aliases
    property alias grid: bucketsList
    property alias selectionActionBar: selectionActionBar
    property alias notification: notification
    property alias remorse: deleteRemorse

    // Header
    property string pageTitle: ""
    property Component heroOverlayContent: null
    property Component heroFallbackContent: null
    property Component headerExtras: null
    property bool heroEnabled: true
    property bool filterBarVisible: true
    property bool favoritesButtonVisible: true
    readonly property bool heroVisible: heroEnabled && heroAssetIds.length > 0
    readonly property real headerTopMargin: heroVisible ? page.height / 2 : 0
    property bool gridVisible: true

    // Pull down menu
    property Component pullDownMenu: null
    property bool pullDownEnabled: model.selectedCount === 0

    // Default action: true syncEngine.sync(), false page.refresh()
    property bool refreshMenuSyncs: true

    // Filter state
    property int assetsPerRow: isPortrait ? settingsManager.assetsPerRow : (settingsManager.assetsPerRow * 2)
    property string activeFilter: "taken"
    property string sortOrder: "desc"
    property bool showFavorites: false
    property var queryParams: ({"order": "desc"})

    // Empty/loading
    property string loadingMessage: ""
    property string emptyMessage: ""
    property string emptyHint: ""
    property string emptyIconSource: "image://theme/icon-m-image"
    property bool emptyVisible: !effectiveLoading && model.totalCount === 0
    property bool loadingIndicatorActive: externalLoading || (model.loading && model.bucketCount === 0)

    // Selection bar states (pages may override)
    property bool selectionBarVisible: model.selectedCount > 0
    property bool selectionAllFavorites: model.selectedCount > 0 && model.selectionSummary.allFavorites
    property bool selectionAnyFavorite: model.selectedCount > 0 && model.selectionSummary.anyFavorite
    property bool selectionCanStack: model.selectedCount > 1 && !model.selectionSummary.anyStack && !model.selectionSummary.otherOwner
    property bool selectionOtherOwner: model.selectedCount > 0 && model.selectionSummary.otherOwner
    property bool selectionHasLocal: model.selectedCount > 0 && model.selectionSummary.hasLocal
    property bool selectionHasRemote: model.selectedCount > 0 && model.selectionSummary.hasRemote
    property bool showArchive: false
    property bool isArchivePage: false
    property bool isTrashPage: false
    property bool isLockedFolderPage: false

    // Default actions and signals
    property bool handleAssetClicked: true
    property var assetDetailExtraProps: ({})
    signal assetClicked(string assetId, bool isFavorite, bool isVideo, string thumbhash, int currentIndex, string stackId, int stackAssetCount)
    signal shareRequested()
    signal addToAlbumRequested()
    signal downloadRequested()
    signal deleteRequested()
    signal restoreRequested()
    signal uploadRequested()
    signal stackRequested()
    property bool handleShare: true
    property bool handleAddToAlbum: true
    property bool handleDownload: true
    property bool handleDelete: true
    property bool deletePermanently: false
    property bool handleVisibility: true
    property bool handleFavorites: true
    property bool handleRestore: true
    property bool clearSelectionOnAlbumAccept: false

    // Notification
    property bool notifyFavorites: true
    property var favoritesNotificationFunc: null
    property bool notifyVisibility: true
    property bool notifyDeleted: true
    property bool notifyDownloaded: true
    property bool notifyAddedToAlbum: true
    property bool notifyErrors: true
    property string archiveNotificationText: {
        //% "Moved to archive"
        return qsTrId("notification.movedToArchive")
    }
    property string lockedNotificationText: {
        //% "Moved to locked folder"
        return qsTrId("notification.movedToLockedFolder")
    }
    property string timelineNotificationText: ""

    TimelineModel {
        id: timelineModel
        context: page.contextId
        queryParams: page.queryParams
    }

    function reload() {
        bucketsList.resetScroll()
        model.clear()
        model.setLoading(true)
        model.setGroupByCreatedAt(activeFilter === "created")
        var params = {}
        for (var key in baseQueryParams) params[key] = baseQueryParams[key]
        params["order"] = sortOrder
        if (showFavorites) params["isFavorite"] = true
        queryParams = params
        model.fetchBuckets()
    }

    function refresh() {
        if (refreshHook) {
            refreshHook()
        } else {
            reload()
        }
    }

    TimelineGrid {
        id: bucketsList
        anchors.fill: parent
        anchors.bottomMargin: selectionActionBar.shown ? selectionActionBar.contentHeight : 0
        visible: page.gridVisible

        assetModel: timelineModel
        columns: page.assetsPerRow

        Loader {
            sourceComponent: page.pullDownMenu ? page.pullDownMenu : defaultPullDownMenu
        }

        headerComponent: Component {
            Column {
                width: bucketsList.width
                spacing: 0

                HeroHeader {
                    width: parent.width
                    flickable: bucketsList
                    heroAssetIds: page.heroEnabled ? model.heroAssetIds : []
                    heroHeight: page.height / 2
                    title: page.pageTitle
                    running: page.status === PageStatus.Active
                    overlayContent: page.heroOverlayContent
                    fallbackContent: page.heroFallbackContent
                }

                Loader {
                    width: parent.width
                    sourceComponent: page.headerExtras
                }

                FilterBar {
                    visible: page.filterBarVisible
                    activeFilter: page.activeFilter
                    sortOrder: page.sortOrder
                    showFavorites: page.showFavorites
                    favoritesButtonVisible: page.favoritesButtonVisible
                    onFilterActivated: {
                        page.activeFilter = filter
                        page.refresh()
                    }
                    onFilterFavorites: {
                        page.showFavorites = showFavorites
                        page.refresh()
                    }
                    onSortOrderToggled: {
                        page.sortOrder = order
                        page.refresh()
                    }
                }

                Item {
                    width: parent.width
                    height: Theme.paddingSmall
                }
            }
        }

        onAssetClicked: {
            var props = {
                "assetId": assetId,
                "isFavorite": isFavorite,
                "isVideo": isVideo,
                "thumbhash": thumbhash,
                "currentIndex": currentIndex,
                "assetModel": timelineModel
            }
            for (var k in page.assetDetailExtraProps) props[k] = page.assetDetailExtraProps[k]
            if (page.handleAssetClicked) {
                pageStack.push(Qt.resolvedUrl("../pages/AssetDetailPage.qml"), props)
            }
            page.assetClicked(assetId, isFavorite, isVideo, thumbhash, currentIndex, stackId, stackAssetCount)
        }

        onColumnsSettled: {
            settingsManager.assetsPerRow = isPortrait ? columns : Math.ceil(columns / 2)
        }
    }

    Component {
        id: defaultPullDownMenu
        PullDownMenu {
            enabled: page.pullDownEnabled
            MenuItem {
                //% "Refresh"
                text: qsTrId("pullDownMenu.refresh")
                onClicked: {
                    if (page.refreshMenuSyncs) syncEngine.sync()
                    else page.refresh()
                }
            }
        }
    }

    LoadingIndicator {
        anchors {
            left: bucketsList.left
            right: bucketsList.right
            top: bucketsList.top
            topMargin: page.headerTopMargin
            bottom: bucketsList.bottom
        }
        loading: page.loadingIndicatorActive
        message: page.loadingMessage
    }

    EmptyState {
        anchors {
            left: bucketsList.left
            right: bucketsList.right
            top: bucketsList.top
            topMargin: page.headerTopMargin
            bottom: bucketsList.bottom
        }
        visible: page.emptyVisible
        iconSource: page.emptyIconSource
        message: page.emptyMessage
        hint: page.emptyHint
    }

    SelectionActionBar {
        id: selectionActionBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom

        visible: page.selectionBarVisible
        selectedCount: model.selectedCount
        allAreFavorites: page.selectionAllFavorites
        hasAnyFavorites: page.selectionAnyFavorite
        canStack: page.selectionCanStack
        hasSelectedOtherOwner: page.selectionOtherOwner
        selectionHasLocal: page.selectionHasLocal
        selectionHasRemote: page.selectionHasRemote
        showArchive: page.showArchive
        isArchivePage: page.isArchivePage
        isTrashPage: page.isTrashPage
        isLockedFolderPage: page.isLockedFolderPage

        onAddToFavorites: {
            page.favoritesActionRequested(true)
            if (page.handleFavorites) {
                var selectedIds = model.getSelectedAssetIds()
                if (selectedIds.length > 0) immichApi.toggleFavorite(selectedIds, true)
            }
        }
        onRemoveFromFavorites: {
            page.favoritesActionRequested(false)
            if (page.handleFavorites) {
                var selectedIds = model.getSelectedAssetIds()
                if (selectedIds.length > 0) immichApi.toggleFavorite(selectedIds, false)
            }
        }
        onShare: {
            page.shareRequested()
            if (page.handleShare) {
                var selectedIds = model.getSelectedAssetIds()
                if (selectedIds.length === 0) return
                pageStack.push(Qt.resolvedUrl("../pages/SharePage.qml"), {
                    "assetIds": selectedIds,
                    "shareType": "INDIVIDUAL"
                })
            }
        }
        onAddToAlbum: {
            page.addToAlbumRequested()
            if (page.handleAddToAlbum) {
                var selectedIds = model.getSelectedAssetIds()
                if (selectedIds.length === 0) return
                var dialog = pageStack.push(Qt.resolvedUrl("../pages/AlbumPickerPage.qml"), {
                    "assetIds": selectedIds
                })
                if (page.clearSelectionOnAlbumAccept) {
                    dialog.accepted.connect(function() {
                        model.clearSelection()
                    })
                }
            }
        }
        onDownload: {
            page.downloadRequested()
            if (page.handleDownload) {
                var selectedIds = model.getSelectedAssetIds()
                for (var i = 0; i < selectedIds.length; i++) {
                    immichApi.downloadAsset(selectedIds[i])
                }
                model.clearSelection()
                notification.show(TimelineHelper.downloadingNotification(selectedIds.length))
            }
        }
        onDeleteSelected: {
            page.deleteRequested()
            if (page.handleDelete) {
                var selectedIds = model.getSelectedAssetIds()
                deleteRemorse.execute(TimelineHelper.deletingNotification(selectedIds.length), function() {
                    immichApi.deleteAssets(selectedIds, page.deletePermanently)
                    model.clearSelection()
                })
            }
        }
        onRestoreFromTrash: {
            page.restoreRequested()
            if (page.handleRestore) {
                var selectedIds = model.getSelectedAssetIds()
                immichApi.restoreFromTrash(selectedIds)
            }
        }
        onMoveToArchive: {
            if (page.handleVisibility) {
                var selectedIds = model.getSelectedAssetIds()
                if (selectedIds.length > 0) {
                    immichApi.changeAssetVisibility(selectedIds, "archive")
                    model.clearSelection()
                }
            }
        }
        onMoveToLockedFolder: {
            if (page.handleVisibility) {
                var selectedIds = model.getSelectedAssetIds()
                if (selectedIds.length > 0) {
                    immichApi.changeAssetVisibility(selectedIds, "locked")
                    model.clearSelection()
                }
            }
        }
        onRemoveFromArchive: {
            if (page.handleVisibility) {
                var selectedIds = model.getSelectedAssetIds()
                immichApi.changeAssetVisibility(selectedIds, "timeline")
                model.clearSelection()
            }
        }
        onRemoveFromLockedFolder: {
            if (page.handleVisibility) {
                var selectedIds = model.getSelectedAssetIds()
                immichApi.changeAssetVisibility(selectedIds, "timeline")
                model.clearSelection()
            }
        }
        onUpload: page.uploadRequested()
        onStackSelected: {
            page.stackRequested()
            var selectedIds = model.getSelectedAssetIds()
            if (selectedIds.length > 0) {
                immichApi.createStack(selectedIds)
            }
        }
        onClearSelection: model.clearSelection()
    }

    signal favoritesActionRequested(bool favorite)

    // Hide scroll to top button or selected count button (e.g. on PIN pad)
    property bool chromeForceHidden: false

    ScrollToTopButton {
        targetFlickable: bucketsList
        actionBarHeight: selectionActionBar.shown ? selectionActionBar.contentHeight : 0
        forceHidden: page.chromeForceHidden || selectionActionBar.activeMenuType !== ""
    }

    SelectedCountButton {
        selectedCount: model.selectedCount
        actionBarHeight: selectionActionBar.shown ? selectionActionBar.contentHeight : 0
        forceHidden: (selectionActionBar.landscape && selectionActionBar.shown) || page.chromeForceHidden || selectionActionBar.activeMenuType !== ""
        onClearSelection: model.clearSelection()
    }

    RemorsePopup {
        id: deleteRemorse
    }

    Connections {
        target: immichApi
        onErrorOccurred: {
            model.setLoading(false)
            if (page.notifyErrors) notification.showError(error)
        }
        onAssetsDeleted: {
            if (page.notifyDeleted) {
                notification.show(TimelineHelper.deletedNotification(assetIds.length))
            }
        }
        onAssetDownloaded: {
            if (page.notifyDownloaded) {
                //% "Downloaded to: %1"
                notification.show(qsTrId("notification.downloaded").arg(filePath))
            }
        }
        onAssetsAddedToAlbum: {
            model.clearSelection()
            if (page.notifyAddedToAlbum) {
                //% "Added asset(s) to album"
                notification.show(qsTrId("notification.addedToAlbum"))
            }
        }
        onFavoritesToggled: {
            model.clearSelection()
            if (page.notifyFavorites) {
                var text = page.favoritesNotificationFunc ? page.favoritesNotificationFunc(isFavorite, assetIds.length) : TimelineHelper.favoritesNotification(isFavorite, assetIds.length)
                if (text !== "") notification.show(text)
            }
        }
        onAssetVisibilityChanged: {
            model.clearSelection()
            if (!page.notifyVisibility) return
            if (visibility === "archive") {
                if (page.archiveNotificationText !== "") notification.show(page.archiveNotificationText)
            } else if (visibility === "locked") {
                if (page.lockedNotificationText !== "") notification.show(page.lockedNotificationText)
            } else if (visibility === "timeline") {
                if (page.timelineNotificationText !== "") notification.show(page.timelineNotificationText)
            }
        }
    }

    property bool notificationAboveBar: true

    NotificationBanner {
        id: notification
        anchors.bottom: page.notificationAboveBar && model.selectedCount > 0 ? selectionActionBar.top : parent.bottom
    }

    Component.onCompleted: {
        model.setUserId(authManager.userId)
        if (page.autoRefresh) page.refresh()
    }
}
