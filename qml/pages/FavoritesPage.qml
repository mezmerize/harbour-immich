import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

TimelineAssetPage {
    id: favoritesPage
    objectName: "favoritesPage"

    contextId: "favorites"
    baseQueryParams: { "isFavorite": true, "order": favoritesPage.sortOrder }
    showFavorites: true
    favoritesButtonVisible: false

    //% "Favorites"
    pageTitle: qsTrId("favoritesPage.favorites")
    //% "Loading favorites..."
    loadingMessage: qsTrId("favoritesPage.loading")
    //% "No favorite assets"
    emptyMessage: qsTrId("favoritesPage.noAssets")
    //% "Add favorites to quickly find your best pictures and videos"
    emptyHint: qsTrId("favoritesPage.noAssetsInfo")
    emptyIconSource: "image://theme/icon-m-favorite"

    selectionAllFavorites: true
    pullDownEnabled: true

    favoritesNotificationFunc: function(isFavorite, count) {
        //% "Removed from favorites"
        return isFavorite ? "" : qsTrId("notification.removedFromFavorites")
    }

    heroOverlayContent: Component {
        Column {
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: Theme.horizontalPageMargin
                rightMargin: Theme.horizontalPageMargin
                bottomMargin: Theme.paddingLarge
            }
            spacing: Theme.paddingSmall / 2

            Label {
                width: parent.width
                text: page.pageTitle
                font.pixelSize: Theme.fontSizeExtraLarge
                font.bold: true
                color: Theme.primaryColor
                truncationMode: TruncationMode.Fade
            }

            Label {
                text: page.model.totalCount === 1
                    //% "1 asset"
                    ? qsTrId("favoritesPage.asset")
                    //% "%1 assets"
                    : qsTrId("favoritesPage.assets").arg(page.model.totalCount)
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
            }
        }
    }

    heroFallbackContent: Component {
        Label {
            x: Theme.horizontalPageMargin
            width: page.width - 2 * Theme.horizontalPageMargin
            visible: page.model.totalCount > 0
            text: page.model.totalCount === 1 ? qsTrId("favoritesPage.asset") : qsTrId("favoritesPage.assets").arg(page.model.totalCount)
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.secondaryHighlightColor
        }
    }
}
