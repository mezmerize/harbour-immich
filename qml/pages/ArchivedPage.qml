import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

TimelineAssetPage {
    id: page
    objectName: "archivedPage"

    contextId: "archived"
    baseQueryParams: {
        "isArchived": true,
        "order": page.sortOrder
    }
    isArchivePage: true

    //% "Archived"
    pageTitle: qsTrId("archivedPage.archived")
    //% "Loading archived assets..."
    loadingMessage: qsTrId("archivedPage.loading")
    //% "No archived assets"
    emptyMessage: qsTrId("archivedPage.noAssets")
    //% "Archive photos and videos to hide them from your view"
    emptyHint: qsTrId("archivedPage.noAssetsInfo")
    emptyIconSource: "image://theme/icon-m-file-archive-folder"

    archiveNotificationText: ""
    //% "Removed from archive"
    timelineNotificationText: qsTrId("notification.removedFromArchive")
    //% "Moved to locked folder"
    lockedNotificationText: qsTrId("notification.movedToLockedFolder")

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
                    ? qsTrId("archivedPage.asset")
                    //% "%1 assets"
                    : qsTrId("archivedPage.assets").arg(page.model.totalCount)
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
            text: page.model.totalCount === 1 ? qsTrId("archivedPage.asset") : qsTrId("archivedPage.assets").arg(page.model.totalCount)
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.secondaryHighlightColor
        }
    }
}
