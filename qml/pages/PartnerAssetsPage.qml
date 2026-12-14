import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

TimelineAssetPage {
    id: page
    objectName: "partnerAssetsPage"

    property string partnerId: ""
    property string partnerName: ""
    property bool inTimeline: false

    contextId: "partner-" + partnerId
    baseQueryParams: {
        "personIds": [page.partnerId],
        "order": page.sortOrder
    }
    favoritesButtonVisible: false

    //% "%1's assets"
    pageTitle: qsTrId("partnerAssetsPage.title").arg(partnerName)
    //% "Loading partner assets..."
    loadingMessage: qsTrId("partnerAssetsPage.loading")
    //% "No shared assets"
    emptyMessage: qsTrId("partnerAssetsPage.noAssets")
    //% "Your sharing partner hasn't shared any assets yet"
    emptyHint: qsTrId("partnerAssetsPage.noAssetsInfo")

    assetDetailExtraProps: ({ "partnerShowInTimeline": page.inTimeline })

    pullDownMenu: Component {
        PullDownMenu {
            enabled: page.pullDownEnabled

            MenuItem {
                //% "Refresh"
                text: qsTrId("pullDownMenu.refresh")
                onClicked: syncEngine.sync()
            }

            MenuItem {
                text: page.inTimeline
                    //% "Hide from timeline"
                    ? qsTrId("pullDownMenu.hideFromTimeline")
                    //% "Show in timeline"
                    : qsTrId("pullDownMenu.showOnTimeline")
                onClicked: {
                    page.inTimeline = !page.inTimeline
                    immichApi.updatePartner(page.partnerId, page.inTimeline)
                }
            }
        }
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
                    ? qsTrId("partnerAssetsPage.asset")
                    //% "%1 assets"
                    : qsTrId("partnerAssetsPage.assets").arg(page.model.totalCount)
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
            text: page.model.totalCount === 1 ? qsTrId("partnerAssetsPage.asset") : qsTrId("partnerAssetsPage.assets").arg(page.model.totalCount)
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.secondaryHighlightColor
        }
    }
}
