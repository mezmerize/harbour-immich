import QtQuick 2.6
import Sailfish.Silica 1.0
import "../components"
import "../components/TimelineHelper.js" as TimelineHelper

TimelineAssetPage {
    id: page

    property bool authenticated: false
    property bool loadingStatus: true
    property bool pinExists: false
    property bool checkingPin: false
    property string enteredPin: ""
    property bool creatingPin: false
    property string firstPin: ""

    contextId: "locked"
    autoRefresh: false
    isLockedFolderPage: true
    gridVisible: authenticated
    selectionBarVisible: authenticated && model.selectedCount > 0
    emptyVisible: authenticated && !model.loading && model.totalCount === 0
    loadingIndicatorActive: authenticated && model.loading && model.bucketCount === 0
    chromeForceHidden: !authenticated
    notifyFavorites: false
    notifyDeleted: false
    notifyVisibility: false
    notifyErrors: false
    assetDetailExtraProps: { "isLockedAsset": true }

    //% "Locked Folder"
    pageTitle: qsTrId("lockedFolderPage.lockedFolder")
    //% "Loading locked folder assets..."
    loadingMessage: qsTrId("lockedFolderPage.loading")
    //% "Locked folder is empty"
    emptyMessage: qsTrId("lockedFolderPage.noAssets")
    //% "Photos and videos in the locked folder are hidden and won't show up as you browse or search your library"
    emptyHint: qsTrId("lockedFolderPage.noAssetsInfo")
    emptyIconSource: "image://theme/icon-m-device-lock"

    function pinEntryLabel() {
        if (loadingStatus) return ""
        if (!pinExists) {
            if (creatingPin) {
                //% "Re-enter your 6-digit PIN to confirm"
                return qsTrId("lockedFolderPage.confirmPin")
            }
            //% "Create a 6-digit PIN for your locked folder"
            return qsTrId("lockedFolderPage.createNewPin")
        }
        //% "Enter your 6-digit PIN to access the locked folder"
        return qsTrId("lockedFolderPage.enterPin")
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
                text: model.totalCount === 1
                    //% "1 asset"
                    ? qsTrId("lockedFolderPage.asset")
                    //% "%1 assets"
                    : qsTrId("lockedFolderPage.assets").arg(model.totalCount)
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
            }
        }
    }

    heroFallbackContent: Component {
        Column {
            width: parent.width

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: model.totalCount > 0
                text: model.totalCount === 1 ? qsTrId("lockedFolderPage.asset") : qsTrId("lockedFolderPage.assets").arg(model.totalCount)
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
            }
        }
    }

    // PIN entry view (not authenticated)
    SilicaFlickable {
        id: pinFlickable
        anchors.fill: parent
        contentHeight: pinColumn.height
        visible: !page.authenticated

        Column {
            id: pinColumn
            width: parent.width

            PageHeader {
                title: page.pageTitle
            }

            Column {
                width: parent.width
                spacing: Theme.paddingLarge

                Item {
                    width: 1
                    height: Theme.paddingLarge * 2
                }

                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    source: "image://theme/icon-m-device-lock"
                    color: Theme.highlightColor
                }

                LoadingIndicator {
                    anchors.horizontalCenter: parent.horizontalCenter
                    loading: page.loadingStatus
                    indicatorSize: Theme.iconSizeMedium
                }

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    horizontalAlignment: Text.AlignHCenter
                    text: page.pinEntryLabel()
                    color: Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeMedium
                    wrapMode: Text.WordWrap
                    visible: !page.loadingStatus
                }

                PinPad {
                    id: pinPad
                    width: parent.width
                    visible: !page.loadingStatus
                    enabled: !page.checkingPin

                    onCompleted: {
                        page.enteredPin = pin
                        if (page.pinExists) {
                            // Verify existing PIN
                            page.checkingPin = true
                            immichApi.verifyPinCode(page.enteredPin)
                        } else if (!page.creatingPin) {
                            // First entry of new PIN
                            page.firstPin = page.enteredPin
                            page.enteredPin = ""
                            pinPad.clear()
                            page.creatingPin = true
                        } else {
                            // Confirmation entry
                            if (page.enteredPin === page.firstPin) {
                                page.checkingPin = true
                                immichApi.createPinCode(page.enteredPin)
                            } else {
                                page.enteredPin = ""
                                page.firstPin = ""
                                page.creatingPin = false
                                pinPad.clear()
                                //% "PINs to do not match, try again"
                                notification.show(qsTrId("notification.pinMismatch"))
                            }
                        }
                    }
                }

                LoadingIndicator {
                    anchors.horizontalCenter: parent.horizontalCenter
                    loading: page.checkingPin
                    indicatorSize: Theme.iconSizeMedium
                }
            }
        }
    }

    Component.onCompleted: immichApi.fetchAuthStatus()

    Connections {
        target: immichApi
        onAuthStatusReceived: {
            page.loadingStatus = false
            page.pinExists = pinCodeExists
        }
        onPinCodeVerified: {
            checkingPin = false
            if (success) {
                authenticated = true
                page.reload()
            } else {
                enteredPin = ""
                pinPad.clear()
                //% "Invalid PIN"
                notification.show(qsTrId("notification.invalidPin"))
            }
        }
        onErrorOccurred: {
            if (page.checkingPin) {
                checkingPin = false
                pinPad.clear()
            }
        }
        onPinCodeCreated: {
            //% "PIN created successfully"
            notification.show(qsTrId("notification.pinCreated"))
            pinExists = true
            immichApi.verifyPinCode(enteredPin)
        }
        onAssetsDeleted: {
            if (authenticated) {
                notification.show(TimelineHelper.deletedNotification(assetIds.length))
            }
        }
        onAssetVisibilityChanged: {
            if (authenticated) {
                if (visibility === "timeline") {
                    //% "Removed from locked folder"
                    notification.show(qsTrId("notification.removedFromLockedFolder"))
                } else if (visibility === "archive") {
                    //% "Moved to archive"
                    notification.show(qsTrId("notification.movedToArchive"))
                }
            }
            model.clearSelection()
        }
    }
}
