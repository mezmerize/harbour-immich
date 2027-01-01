import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../components/TimelineHelper.js" as TimelineHelper

TimelineAssetPage {
    id: page

    property string albumId
    property string albumName
    property string albumDescription: ""
    property string albumThumbnailAssetId: ""
    property string albumStartDate: ""
    property string albumEndDate: ""
    property string dateRange: ""
    property bool showDateRange: dateRange !== "" && model.totalCount > 0 && activeFilter === "taken" && !showFavorites

    contextId: "album-" + albumId
    baseQueryParams: { "albumId": page.albumId }
    showArchive: true
    assetDetailExtraProps: { "albumId": page.albumId }
    heroAssetIds: settingsManager.albumHeroMode === "thumbnail" && albumThumbnailAssetId !== "" ? [albumThumbnailAssetId] : model.heroAssetIds

    pageTitle: albumName
    //% "Loading album assets..."
    loadingMessage: qsTrId("albumDetailPage.loading")
    emptyMessage: page.showFavorites
        //% "No favorite assets in this album"
        ? qsTrId("albumDetailPage.noFavorites")
        //% "No assets in this album"
        : qsTrId("albumDetailPage.noAssets")
    emptyIconSource: "image://theme/icon-m-folder"

    function updateDateRange() {
        dateRange = TimelineHelper.computeDateRange(albumStartDate, albumEndDate)
    }

    pullDownMenu: Component {
        PullDownMenu {
            enabled: page.pullDownEnabled

            MenuItem {
                //% "Remove album"
                text: qsTrId("pullDownMenu.removeAlbum")
                //% "Removing album"
                onClicked: page.remorse.execute(qsTrId("notification.removingAlbum"), function() {
                    immichApi.removeAlbum(albumId)
                })
            }

            MenuItem {
                //% "Refresh"
                text: qsTrId("pullDownMenu.refresh")
                onClicked: syncEngine.sync()
            }

            MenuItem {
                //% "Information"
                text: qsTrId("pullDownMenu.information")
                onClicked: {
                    pageStack.push(Qt.resolvedUrl("AlbumInfoPage.qml"), {
                        albumId: albumId
                    })
                }
            }

            MenuItem {
                //% "Share album"
                text: qsTrId("pullDownMenu.shareAlbum")
                onClicked: {
                    pageStack.push(Qt.resolvedUrl("SharePage.qml"), {
                        albumId: albumId,
                        shareType: "ALBUM"
                    })
                }
            }
        }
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
                text: page.albumName
                font.pixelSize: Theme.fontSizeExtraLarge
                font.bold: true
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            Label {
                width: parent.width
                text: page.albumDescription
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                visible: page.albumDescription !== ""
            }

            Row {
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1
                        //% "1 asset"
                        ? qsTrId("albumDetailPage.asset")
                        //% "%1 assets"
                        : qsTrId("albumDetailPage.assets").arg(model.totalCount)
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
                text: page.albumDescription
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                visible: page.albumDescription !== ""
            }

            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingMedium

                Label {
                    text: model.totalCount === 1 ? qsTrId("albumDetailPage.asset") : qsTrId("albumDetailPage.assets").arg(model.totalCount)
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
        onAlbumUpdated: {
            if (albumId === page.albumId) {
                page.albumName = albumName
                page.albumDescription = description
                if (albumThumbnailAssetId) page.albumThumbnailAssetId = albumThumbnailAssetId
            }
        }
        onAlbumRemoved: if (albumId === page.albumId) pageStack.pop()
    }

    Connections {
        target: model
        onBucketsLoaded: page.updateDateRange()
    }
}
