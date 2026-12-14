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
    property bool loading: false
    property string albumId: (linkData && linkData.album) ? linkData.album.id : ""
    property string dateRange: ""
    property bool showDateRange: dateRange !== "" && model.totalCount > 0 && activeFilter === "taken" && !showFavorites

    contextId: "shared-" + (linkId || "")
    baseQueryParams: { "albumId": page.albumId }
    externalLoading: page.loading
    showArchive: true
    refreshMenuSyncs: false
    notificationAboveBar: false
    clearSelectionOnAlbumAccept: true
    notifyFavorites: false
    notifyVisibility: false
    notifyDeleted: false
    notifyDownloaded: false
    notifyAddedToAlbum: false
    notifyErrors: false

    pageTitle: getTitle()
    loadingMessage: ""
    //% "No assets in this share"
    emptyMessage: qsTrId("albumShareDetailPage.noAssets")
    emptyIconSource: "image://theme/icon-m-link"

    refreshHook: function() {
        loading = true
        immichApi.fetchSharedLink(linkId)
    }

    function getTitle() {
        //% "Individual share"
        return SharedLinksHelper.shareTitle(linkData, qsTrId("albumShareDetailPage.title"))
    }

    function getDescription() {
        return SharedLinksHelper.shareDescription(linkData, getTitle())
    }

    function updateDateRange() {
        if (linkData && linkData.album) dateRange = TimelineHelper.computeDateRange(linkData.album.startDate, linkData.album.endDate)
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
                text: page.getTitle()
                font.pixelSize: Theme.fontSizeExtraLarge
                font.bold: true
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            Label {
                visible: page.getDescription() !== ""
                width: parent.width
                text: page.getDescription()
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                truncationMode: TruncationMode.Fade
            }

            Row {
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1
                        //% "1 asset"
                        ? qsTrId("albumShareDetailPage.asset")
                        //% "%1 assets"
                        : qsTrId("albumShareDetailPage.assets").arg(model.totalCount)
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
                visible: page.getDescription() !== ""
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: page.getDescription()
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                wrapMode: Text.WordWrap
                maximumLineCount: 2
            }

            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1 ? qsTrId("albumShareDetailPage.asset") : qsTrId("albumShareDetailPage.assets").arg(model.totalCount)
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
            loading = false
            page.reload()
        }
    }

    Connections {
        target: model
        onBucketsLoaded: page.updateDateRange()
    }
}
