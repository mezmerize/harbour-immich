import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

TimelineAssetPage {
    id: page

    property var searchParams: ({})
    property string smartSearchAssetId: ""
    property var personIds: []
    property string searchTitle: ""
    property var allAssets: []
    property bool loading: true

    contextId: "static"
    externalLoading: page.loading
    sortOrder: searchParams.order ? searchParams.order : "desc"
    favoritesButtonVisible: false
    showArchive: true
    refreshMenuSyncs: false
    notifyFavorites: false
    notifyVisibility: false
    notifyDeleted: false
    notifyDownloaded: false
    notifyAddedToAlbum: false
    notifyErrors: false

    //% "Search Results"
    pageTitle: searchTitle !== "" ? searchTitle : qsTrId("searchResultsPage.searchResults")
    //% "Loading search results..."
    loadingMessage: qsTrId("searchResultsPage.loading")
    //% "No assets"
    emptyMessage: qsTrId("searchResultsPage.noAssets")
    emptyIconSource: "image://theme/icon-m-search"

    function apiRefresh() {
        loading = true
        if (smartSearchAssetId !== "") {
            immichApi.searchSmartByParameters({ "queryAssetId": smartSearchAssetId })
        } else {
            if (personIds.length > 0) {
                var params = searchParams || {}
                params.personIds = personIds
                searchParams = params
            }
            if (searchParams.isSmartSearch) {
                immichApi.searchSmartByParameters(searchParams)
            } else {
                immichApi.searchByParameters(searchParams)
            }
        }
    }

    refreshHook: page.apiRefresh

    function processAssets(results) {
        allAssets = results
        model.setGroupByCreatedAt(activeFilter === "created")
        model.queryParams = { "order": sortOrder }
        model.setAssets(results)
        loading = false
        grid.resetScroll()
    }

    heroOverlayContent: Component {
        Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: Theme.horizontalPageMargin
            anchors.rightMargin: Theme.horizontalPageMargin
            anchors.bottomMargin: Theme.paddingLarge
            spacing: Theme.paddingSmall / 2

            Label {
                width: parent.width
                text: page.pageTitle
                font.pixelSize: Theme.fontSizeExtraLarge
                font.bold: true
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            Row {
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1
                        //% "1 asset"
                        ? qsTrId("searchResultsPage.asset")
                        //% "%1 assets"
                        : qsTrId("searchResultsPage.assets").arg(model.totalCount)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                }
            }
        }
    }

    heroFallbackContent: Component {
        Column {
            width: parent.width

            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1 ? qsTrId("searchResultsPage.asset") : qsTrId("searchResultsPage.assets").arg(model.totalCount)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryHighlightColor
                }
            }
        }
    }

    Connections {
        target: immichApi
        onSearchResultsReceived: page.processAssets(results)
        onFavoritesToggled: {
            var updated = allAssets
            for (var i = 0; i < updated.length; i++) {
                if (assetIds.indexOf(updated[i].id) > -1) updated[i].isFavorite = isFavorite
            }
            allAssets = updated.slice()
            model.setAssets(allAssets)
            model.clearSelection()
            notification.show(isFavorite ? (updated.length === 1
                //% "Added asset to favorites"
                ? qsTrId("notification.addedAssetToFavorites")
                //% "Added %1 assets to favorites"
                : qsTrId("notification.addedAssetsToFavorites").arg(updated.length)) : (updated.length === 1
                //% "Removed asset from favorites"
                ? qsTrId("notification.removedAssetFromFavorites")
                //% "Removed %1 assets from favorites"
                : qsTrId("notification.removedAssetsFromFavorites").arg(updated.length)))
        }
        onAssetVisibilityChanged: {
            if (visibility === "archive") {
                //% "Moved to archive"
                notification.show(qsTrId("notification.movedToArchive"))
            } else if (visibility === "locked") {
                //% "Moved to locked folder"
                notification.show(qsTrId("notification.movedToLockedFolder"))
            }
            model.clearSelection()
            page.refresh()
        }
        onAssetsDeleted: page.refresh()
    }
}
