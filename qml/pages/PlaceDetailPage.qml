import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../components/TimelineHelper.js" as TimelineHelper

TimelineAssetPage {
    id: page

    property string cityName
    property string stateName
    property string countryName
    property var allAssets: []
    property bool loading: true
    property string dateRange: ""
    property bool showDateRange: dateRange !== "" && model.totalCount > 0 && activeFilter === "taken" && !showFavorites

    contextId: "static"
    externalLoading: page.loading
    showArchive: true
    refreshMenuSyncs: false
    notifyFavorites: false
    notifyVisibility: false
    notifyDeleted: false
    notifyDownloaded: false
    notifyAddedToAlbum: false
    notifyErrors: false

    pageTitle: cityName
    //% "Loading assets..."
    loadingMessage: qsTrId("placeDetailPage.loading")
    //% "No assets"
    emptyMessage: qsTrId("placeDetailPage.noAssets")
    emptyIconSource: "image://theme/icon-m-location"

    function apiRefresh() {
        loading = true
        var params = { "order": sortOrder, "size": 250 }
        if (cityName) params["city"] = cityName
        if (stateName) params["state"] = stateName
        if (countryName) params["country"] = countryName
        if (showFavorites) params["isFavorite"] = "true"
        immichApi.searchByParameters(params)
    }

    refreshHook: page.apiRefresh

    function processAssets(results) {
        allAssets = results
        var params = { "order": sortOrder }
        if (showFavorites) params["isFavorite"] = true
        model.queryParams = params
        model.setGroupByCreatedAt(activeFilter === "created")
        model.setAssets(results)
        var minD = null, maxD = null
        for (var i = 0; i < results.length; i++) {
            var a = results[i]
            var dt = a.localDateTime || a.fileCreatedAt || a.createdAt
            if (!dt) continue
            var d = new Date(dt)
            if (minD === null || d < minD) minD = d
            if (maxD === null || d > maxD) maxD = d
        }
        dateRange = minD === null ? "" : TimelineHelper.computeDateRange(minD, maxD)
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
                text: page.cityName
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
                        ? qsTrId("placeDetailPage.asset")
                        //% "%1 assets"
                        : qsTrId("placeDetailPage.assets").arg(model.totalCount)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                }

                Label {
                    text: "·"
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                    visible: page.showDateRange
                }

                Label {
                    text: page.dateRange
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                    visible: page.showDateRange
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
                    text: model.totalCount === 1 ? qsTrId("placeDetailPage.asset") : qsTrId("placeDetailPage.assets").arg(model.totalCount)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryHighlightColor
                }

                Label {
                    text: "·"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryHighlightColor
                    visible: page.showDateRange
                }

                Label {
                    text: page.dateRange
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryHighlightColor
                    visible: page.showDateRange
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
