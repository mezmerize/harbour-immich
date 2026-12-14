import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"

TimelineAssetPage {
    id: page

    property string personId
    property string personName
    property string personBirthDate
    property bool personIsFavorite: false
    property bool personIsHidden: false
    property bool isShared: false
    property string sharedWithText: ""
    property string sharedByText: ""

    contextId: "person-" + personId
    showArchive: true
    assetDetailExtraProps: ({ })

    //% "Unknown"
    pageTitle: personName || qsTrId("personDetailPage.unknown")
    //% "Loading assets..."
    loadingMessage: qsTrId("personDetailPage.loading")
    //% "No assets"
    emptyMessage: qsTrId("personDetailPage.noAssets")
    //% "Only photos from partners and shared albums are shown"
    emptyHint: sharedByText !== "" ? qsTrId("personDetailPage.sharedEmptyHint") : ""
    emptyIconSource: "image://theme/icon-m-people"

    pullDownMenu: Component {
        PullDownMenu {
            enabled: page.pullDownEnabled

            MenuItem {
                //% "Refresh"
                text: qsTrId("pullDownMenu.refresh")
                onClicked: syncEngine.sync()
            }

            MenuItem {
                //% "Manage access"
                text: qsTrId("peoplePage.manageAccess")
                onClicked: {
                    pageStack.push(Qt.resolvedUrl("PersonAccessPage.qml"), {
                        personId: page.personId,
                        personName: page.personName
                    })
                }
            }

            MenuItem {
                //% "Edit person"
                text: qsTrId("pullDownMenu.editPerson")
                onClicked: {
                    var dialog = pageStack.push(Qt.resolvedUrl("../components/EditPersonDialog.qml"), {
                        personName: personName,
                        personBirthDate: personBirthDate,
                        personIsFavorite: personIsFavorite,
                        personIsHidden: personIsHidden,
                        isShared: page.isShared
                    })
                    dialog.accepted.connect(function() {
                        personName = dialog.newName
                        personBirthDate = dialog.newBirthday
                        personIsFavorite = dialog.newFavorite
                        personIsHidden = dialog.newHidden
                        var fields = { "name": personName, "birthDate": personBirthDate, "isFavorite": personIsFavorite, "isHidden": personIsHidden }
                        if (dialog.onlyMe) fields.userId = authManager.userId
                        immichApi.updatePerson(personId, fields)
                    })
                }
            }
        }
    }

    heroOverlayContent: Component {
        Item {
            anchors.fill: parent

            Row {
                anchors {
                    top: parent.top
                    right: parent.right
                    topMargin: Theme.paddingLarge
                    rightMargin: Theme.horizontalPageMargin
                }
                spacing: Theme.paddingMedium

                Icon {
                    width: Theme.iconSizeMedium
                    height: Theme.iconSizeMedium
                    source: "image://theme/icon-m-incognito"
                    visible: page.personIsHidden
                }

                Icon {
                    width: Theme.iconSizeMedium
                    height: Theme.iconSizeMedium
                    source: "image://theme/icon-m-favorite-selected"
                    visible: page.personIsFavorite
                }
            }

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
                    font.pixelSize: Theme.fontSizeExtraLarge; font.bold: true
                    color: Theme.primaryColor
                    truncationMode: TruncationMode.Fade
                }

                Label {
                    width: parent.width
                    visible: personBirthDate !== ""
                    text: personBirthDate !== "" ? Qt.formatDate(new Date(personBirthDate), "dd.MM.yyyy") : ""
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                }

                Label {
                    width: parent.width
                    visible: page.sharedWithText !== ""
                    //% "Shared with %1"
                    text: qsTrId("personDetailPage.sharedWith").arg(page.sharedWithText)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                }

                Label {
                    width: parent.width
                    visible: page.sharedByText !== ""
                    //% "Shared by %1"
                    text: qsTrId("personDetailPage.sharedBy").arg(page.sharedByText)
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.secondaryColor
                }

                Row {
                    spacing: Theme.paddingMedium

                    Label {
                        text: model.totalCount === 1
                            //% "1 asset"
                            ? qsTrId("personDetailPage.asset")
                            //% "%1 assets"
                            : qsTrId("personDetailPage.assets").arg(model.totalCount)
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryHighlightColor
                    }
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
                visible: personBirthDate !== ""
                text: personBirthDate !== "" ? Qt.formatDate(new Date(personBirthDate), "dd.MM.yyyy") : ""
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: page.sharedWithText !== ""
                text: qsTrId("personDetailPage.sharedWith").arg(page.sharedWithText)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: page.sharedByText !== ""
                text: qsTrId("personDetailPage.sharedBy").arg(page.sharedByText)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryColor
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: model.totalCount > 0
                text: model.totalCount === 1 ? qsTrId("personDetailPage.asset") : qsTrId("personDetailPage.assets").arg(model.totalCount)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
            }
        }
    }

    Component.onCompleted: immichApi.fetchPersonShares()

    Connections {
        target: immichApi
        onPersonSharesReceived: {
            var withNames = []
            var byNames = []
            for (var i = 0; i < shares.length; i++) {
                var s = shares[i]
                if (s.personId !== page.personId) continue
                if (s.sharedById === authManager.userId) {
                    var u = s.sharedWith
                    withNames.push(u.name || u.email || "")
                } else if (s.sharedWithId === authManager.userId) {
                    var u2 = s.sharedBy
                    byNames.push(u2.name || u2.email || "")
                }
            }
            page.sharedWithText = withNames.join(", ")
            page.sharedByText = byNames.join(", ")
            page.isShared = page.sharedWithText !== "" || page.sharedByText !== ""
        }
        onPeopleShared: immichApi.fetchPersonShares()
        onPersonUnshared: immichApi.fetchPersonShares()
        onPersonUpdated: {
            if (personId === page.personId)
                //% "Person updated"
                notification.show(qsTrId("notification.personUpdated"))
        }
    }
}
