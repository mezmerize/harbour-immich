import QtQuick 2.6
import Sailfish.Silica 1.0
import QtGraphicalEffects 1.0
import harbour.immich.models 1.0
import "../components"

Page {
    id: page

    // Filter state: "all", "shared", "sharedWithMe", "mine"
    property string activeFilter: "all"
    property var loadedAlbums: []
    property bool sharedSubsetVisible: activeFilter === "shared" || activeFilter === "sharedWithMe"
    property bool loading: true

    // Text filter
    property string filterText: ""

    // Sort field mapping (index matches ComboBox MenuItem order)
    property var sortOptions: [
        { field: "endDate" },
        { field: "startDate" },
        { field: "albumName" },
        { field: "assetCount" },
        { field: "updatedAt" },
        { field: "createdAt" }
    ]

    function setActiveFilter(filterId) {
        if (activeFilter !== filterId) {
            activeFilter = filterId
            applyFilter()
        }
    }

    function toggleSharedWithMeFilter() {
        if (activeFilter === "sharedWithMe") {
            setActiveFilter("shared")
        } else {
            setActiveFilter("sharedWithMe")
        }
    }

    Connections {
        target: syncEngine
        onSyncFinished: if (ok && changed) page.applyFilter()
    }

    function applyFilter() {
        page.loading = true
        immichApi.fetchAlbums(activeFilter)
    }

    AlbumFilterModel {
        id: filteredAlbums
        sourceAlbumModel: albumModel
        filterText: page.filterText
    }

    SilicaGridView {
        id: albumGrid
        anchors.fill: parent
        clip: true
        model: filteredAlbums
        currentIndex: -1
        cellWidth: width / (page.isPortrait ? 2 : 4)
        cellHeight: cellWidth + Theme.fontSizeSmall + Theme.fontSizeExtraSmall + 2 * Theme.paddingMedium + Theme.paddingSmall
        cacheBuffer: Math.round(cellHeight * 3)

        PullDownMenu {
            MenuItem {
                //% "Settings"
                text: qsTrId("pullDownMenu.settings")
                onClicked: pageStack.push(Qt.resolvedUrl("SettingsPage.qml"))
            }

            MenuItem {
                //% "Library"
                text: qsTrId("pullDownMenu.library")
                onClicked: pageStack.push(Qt.resolvedUrl("LibraryPage.qml"))
            }

            MenuItem {
                //% "Search"
                text: qsTrId("pullDownMenu.search")
                onClicked: pageStack.push(Qt.resolvedUrl("SearchPage.qml"))
            }

            MenuItem {
                //% "Timeline"
                text: qsTrId("pullDownMenu.timeline")
                onClicked: pageStack.replaceAbove(null, Qt.resolvedUrl("TimelinePage.qml"))
            }

            MenuItem {
                //% "Refresh"
                text: qsTrId("pullDownMenu.refresh")
                onClicked: syncEngine.sync()
            }
        }

        header: Column {
            width: albumGrid.width

            PageHeader {
                //% "Albums"
                title: qsTrId("albumsPage.albums")
            }

            Grid {
                width: albumGrid.width
                columns: page.isLandscape ? 2 : 1
                verticalItemAlignment: Grid.AlignVCenter

                AlbumFilterBar {
                    width: page.isLandscape ? albumGrid.width / 2 : albumGrid.width
                    maxRowWidth: width
                    activeFilter: page.activeFilter
                    onFilterActivated: page.setActiveFilter(filter)
                }

                // Sort row
                Item {
                    width: page.isLandscape ? albumGrid.width / 2 : albumGrid.width
                    height: Theme.itemSizeExtraSmall

                    BackgroundItem {
                        id: sortOrderButton
                        anchors.right: page.sharedSubsetVisible ? sharedWithMeButton.left : parent.right
                        anchors.rightMargin: page.sharedSubsetVisible ? Theme.paddingSmall : Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.itemSizeSmall
                        height: Theme.itemSizeExtraSmall

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: sortOrderButton.down ? Theme.rgba(Theme.highlightBackgroundColor, 0.4) : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: 100 }
                            }
                        }

                        Icon {
                            anchors.centerIn: parent
                            source: albumModel.sortAscending ? "image://theme/icon-m-up" : "image://theme/icon-m-down"
                            width: Theme.iconSizeSmall
                            height: Theme.iconSizeSmall
                        }

                        onClicked: albumModel.sortAscending = !albumModel.sortAscending
                    }

                    BackgroundItem {
                        id: sharedWithMeButton
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        width: visible ? Theme.itemSizeSmall : 0
                        height: Theme.itemSizeExtraSmall
                        visible: page.sharedSubsetVisible

                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: page.activeFilter === "sharedWithMe" ? Theme.rgba(Theme.highlightBackgroundColor, 0.4) : "transparent"
                            border.width: page.activeFilter === "sharedWithMe" ? 1 : 0
                            border.color: Theme.highlightColor
                        }

                        Icon {
                            anchors.centerIn: parent
                            source: "image://theme/icon-m-message"
                            width: Theme.iconSizeSmall
                            height: Theme.iconSizeSmall
                            color: page.activeFilter === "sharedWithMe" ? Theme.highlightColor : Theme.primaryColor
                        }

                        onClicked: page.toggleSharedWithMeFilter()
                    }

                    ComboBox {
                        id: sortCombo
                        anchors.left: parent.left
                        anchors.right: sortOrderButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        //% "Sort by"
                        label: qsTrId("albumsPage.sortBy")
                        currentIndex: {
                            for (var i = 0; i < page.sortOptions.length; i++) {
                                if (page.sortOptions[i].field === albumModel.sortField) return i
                            }
                            return 0
                        }

                        menu: ContextMenu {
                            //% "Most recent photo"
                            MenuItem { text: qsTrId("albumsPage.sortEndDate") }
                            //% "Oldest photo"
                            MenuItem { text: qsTrId("albumsPage.sortStartDate") }
                            //% "Album title"
                            MenuItem { text: qsTrId("albumsPage.sortAlbumName") }
                            //% "Number of assets"
                            MenuItem { text: qsTrId("albumsPage.sortAssetCount") }
                            //% "Last modified"
                            MenuItem { text: qsTrId("albumsPage.sortUpdatedAt") }
                            //% "Created date"
                            MenuItem { text: qsTrId("albumsPage.sortCreatedAt") }
                        }

                        onCurrentIndexChanged: {
                            if (currentIndex >= 0 && currentIndex < page.sortOptions.length) {
                                albumModel.sortField = page.sortOptions[currentIndex].field
                            }
                        }
                    }
                }
            }

            SearchField {
                id: albumSearchField
                width: albumGrid.width
                //% "Filter albums..."
                placeholderText: qsTrId("albumsPage.filter")
                onTextChanged: page.filterText = text.toLowerCase()
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: focus = false
            }
        }

        delegate: BackgroundItem {
            id: albumDelegate
            width: albumGrid.cellWidth
            height: albumGrid.cellHeight

            Item {
                anchors.fill: parent
                anchors.leftMargin: Theme.paddingMedium / 2
                anchors.rightMargin: Theme.paddingMedium / 2

                Item {
                    id: gridThumbnailArea
                    width: parent.width
                    height: width

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)
                        radius: Theme.paddingMedium
                        visible: gridThumbnail.status !== Image.Ready
                    }

                    Icon {
                        anchors.centerIn: parent
                        source: "image://theme/icon-m-image"
                        visible: gridThumbnail.status !== Image.Ready
                    }

                    Image {
                        id: gridThumbnail
                        anchors.fill: parent
                        fillMode: Image.PreserveAspectCrop
                        source: albumThumbnailAssetId ? "image://immich/thumbnail/" + albumThumbnailAssetId : ""
                        asynchronous: true
                        sourceSize.width: width
                        sourceSize.height: height
                        visible: status === Image.Ready
                        layer.enabled: status === Image.Ready
                        layer.effect: OpacityMask {
                            maskSource: Item {
                                width: gridThumbnail.width
                                height: gridThumbnail.height

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Theme.paddingMedium
                                }
                            }
                        }
                    }
                }

                Label {
                    id: gridNameLabel
                    anchors.top: gridThumbnailArea.bottom
                    anchors.topMargin: Theme.paddingSmall
                    width: parent.width
                    text: albumName
                    color: albumDelegate.highlighted ? Theme.highlightColor : Theme.primaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    truncationMode: TruncationMode.Fade
                }

                Label {
                    anchors.top: gridNameLabel.bottom
                    width: parent.width
                    text: (assetCount === 1
                        //% "1 asset"
                        ? qsTrId("albumsPage.asset")
                        //% "%1 assets"
                        : qsTrId("albumsPage.assets").arg(assetCount)) + (isOwned ? "" : " · " +
                        //% "Shared by %1"
                        qsTrId("albumsPage.sharedBy").arg(ownerName))
                    color: albumDelegate.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                    truncationMode: TruncationMode.Fade
                }
            }

            onClicked: {
                pageStack.push(Qt.resolvedUrl("AlbumDetailPage.qml"), {
                    albumId: albumId,
                    albumName: albumName,
                    albumDescription: albumDescription || "",
                    albumThumbnailAssetId: albumThumbnailAssetId || "",
                    albumStartDate: startDate || "",
                    albumEndDate: endDate || ""
                })
            }
        }

        VerticalScrollDecorator {}
    }

    // Loading indicator
    LoadingIndicator {
        anchors.fill: albumGrid
        loading: page.loading && filteredAlbums.count === 0
        //% "Loading albums..."
        message: qsTrId("albumsPage.loading")
    }

    // Empty state
    EmptyState {
        anchors.fill: albumGrid
        visible: !page.loading && filteredAlbums.count === 0
        iconSource: page.activeFilter === "all" ? "image://theme/icon-m-folder" : page.activeFilter === "shared" ? "image://theme/icon-m-share" : page.activeFilter === "sharedWithMe" ? "image://theme/icon-m-message" : "image://theme/icon-m-person"
        message: page.activeFilter === "all"
            //% "No albums"
            ? qsTrId("albumsPage.noAlbums") : page.activeFilter === "shared"
            //% "No shared albums"
            ? qsTrId("albumsPage.noSharedAlbums") : page.activeFilter === "sharedWithMe"
            //% "No albums shared with you"
            ? qsTrId("albumsPage.noSharedWithMeAlbums")
            //% "No personal albums"
            : qsTrId("albumsPage.noMyAlbums")
        hint: page.activeFilter === "all"
            //% "Pull down to refresh or create albums in Immich"
            ? qsTrId("albumsPage.noAllAlbumsHint") : page.activeFilter === "shared"
            //% "Shared albums will appear here"
            ? qsTrId("albumsPage.noSharedAlbumsHint") : page.activeFilter === "sharedWithMe"
            //% "Albums shared with you will appear here"
            ? qsTrId("albumsPage.noSharedWithMeAlbumsHint")
            //% "Create an album in Immich to see it here"
            : qsTrId("albumsPage.noMyAlbumsHint")
    }

    ScrollToTopButton {
        targetFlickable: albumGrid
    }

    Connections {
        target: immichApi
        onAlbumsReceived: {
            if (page.status !== PageStatus.Active) return
            page.loading = false
            page.loadedAlbums = albums
        }
        onAlbumUpdated: albumModel.updateAlbumMetadata(albumId, albumName, albumThumbnailAssetId)
        onErrorOccurred: if (page.status === PageStatus.Active) page.loading = false
    }

    onStatusChanged: if (status === PageStatus.Active) page.applyFilter()
}
