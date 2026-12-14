import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../components/TimelineHelper.js" as TimelineHelper
import "../components/SharedLinksHelper.js" as SharedLinksHelper

TimelineAssetPage {
    id: page

    property string linkId: ""
    property string linkTitle: getTitle()
    property string linkDescription: getDescription()
    property var linkData: ({})
    property var allAssets: []
    property bool loading: false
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

    pageTitle: linkTitle
    loadingMessage: ""
    //% "No assets in this share"
    emptyMessage: qsTrId("individualShareDetailPage.noAssets")
    emptyIconSource: "image://theme/icon-m-link"

    function apiRefresh() {
        loading = true
        immichApi.fetchSharedLink(linkId)
    }

    refreshHook: page.apiRefresh

    function getTitle() {
        //% "Individual share"
        return SharedLinksHelper.shareTitle(linkData, qsTrId("individualShareDetailPage.title"))
    }

    function getDescription() {
        return SharedLinksHelper.shareDescription(linkData, getTitle())
    }

    function processAssets() {
        var results = []
        var raw = linkData.assets || []
        for (var i = 0; i < raw.length; i++) results.push(raw[i])
        allAssets = results
        var params = { "order": sortOrder }
        if (showFavorites) params["isFavorite"] = true
        model.queryParams = params
        model.setGroupByCreatedAt(activeFilter === "created")
        model.setAssets(results)
        var minD = null, maxD = null
        for (var j = 0; j < results.length; j++) {
            var a = results[j]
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
                text: page.linkTitle
                font.pixelSize: Theme.fontSizeExtraLarge
                font.bold: true
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            Label {
                visible: page.linkDescription !== ""
                width: parent.width
                text: page.linkDescription
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                truncationMode: TruncationMode.Fade
            }

            Row {
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1
                        //% "1 asset"
                        ? qsTrId("individualShareDetailPage.asset")
                        //% "%1 assets"
                        : qsTrId("individualShareDetailPage.assets").arg(model.totalCount)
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

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: page.linkTitle
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                wrapMode: Text.WordWrap
                maximumLineCount: 2
            }

            Label {
                visible: page.linkDescription !== ""
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: page.linkDescription
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                wrapMode: Text.WordWrap
                maximumLineCount: 2
            }

            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1 ? qsTrId("individualShareDetailPage.asset") : qsTrId("individualShareDetailPage.assets").arg(model.totalCount)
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
        onSharedLinkReceived: {
            if (linkId !== link.id) return
            linkData = link
            page.processAssets()
        }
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
