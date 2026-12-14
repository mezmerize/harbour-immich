import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../components/TimelineHelper.js" as TimelineHelper

TimelineAssetPage {
    id: page
    objectName: "trashPage"

    contextId: "trash"
    baseQueryParams: {
        "isTrashed": true,
        "order": page.sortOrder
    }
    isTrashPage: true
    heroEnabled: false
    deletePermanently: true
    notifyFavorites: false
    notifyVisibility: false
    assetDetailExtraProps: { "isTrashedAsset": true }

    //% "Trash"
    pageTitle: qsTrId("trashPage.trash")
    //% "Loading trashed assets..."
    loadingMessage: qsTrId("trashPage.loading")
    //% "Trash is empty"
    emptyMessage: qsTrId("trashPage.noAssets")
    //% "Trashed photos and videos will show up here"
    emptyHint: qsTrId("trashPage.noAssetsInfo")
    emptyIconSource: "image://theme/icon-m-delete"

    pullDownMenu: Component {
        PullDownMenu {
            enabled: page.pullDownEnabled

            MenuItem {
                //% "Refresh"
                text: qsTrId("pullDownMenu.refresh")
                onClicked: syncEngine.sync()
            }

            MenuItem {
                //% "Restore all"
                text: qsTrId("pullDownMenu.restoreAll")
                visible: page.model.totalCount > 0
                onClicked: {
                    page.remorse.execute(
                        //% "Restoring all items from trash"
                        qsTrId("notification.restoringAll"), function() {
                        immichApi.restoreAllTrash()
                    })
                }
            }

            MenuItem {
                //% "Empty trash"
                text: qsTrId("pullDownMenu.emptyTrash")
                visible: page.model.totalCount > 0
                onClicked: {
                    page.remorse.execute(
                        //% "Permanently deleting all trashed items"
                        qsTrId("notification.emptyingTrash"), function() {
                        immichApi.emptyTrash()
                    })
                }
            }
        }
    }

    headerExtras: Component {
        Column {
            width: parent.width

            Rectangle {
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                height: infoBannerColumn.height + 2 * Theme.paddingMedium
                radius: Theme.paddingMedium
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                visible: page.model.totalCount > 0

                Column {
                    id: infoBannerColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: Theme.paddingMedium
                    spacing: Theme.paddingSmall

                    Row {
                        spacing: Theme.paddingMedium
                        anchors.horizontalCenter: parent.horizontalCenter

                        Icon {
                            source: "image://theme/icon-s-high-importance"
                            color: Theme.highlightColor
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.iconSizeSmall
                            height: Theme.iconSizeSmall
                        }

                        Label {
                            //% "Trashed items will be permanently deleted after 30 days"
                            text: qsTrId("trashPage.autoDeleteInfo")
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.highlightColor
                            wrapMode: Text.WordWrap
                            width: page.grid.width - 2 * Theme.horizontalPageMargin - 2 * Theme.paddingMedium - Theme.iconSizeSmall - Theme.paddingMedium
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: Theme.paddingMedium
                visible: page.model.totalCount > 0
            }
        }
    }

    Connections {
        target: immichApi
        onTrashRestored: {
            //% "Restored from trash"
            notification.show(qsTrId("notification.restored"))
            model.clearSelection()
        }
        onTrashEmptied: {
            //% "Trash emptied"
            notification.show(qsTrId("notification.emptied"))
        }
        onAllTrashRestored: {
            //% "All items restored"
            notification.show(qsTrId("notification.allRestored"))
        }
    }
}
