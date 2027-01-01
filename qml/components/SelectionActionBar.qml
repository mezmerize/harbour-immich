import QtQuick 2.6
import Sailfish.Silica 1.0
import QtFeedback 5.0

Item {
    id: actionBar
    width: parent.width
    height: contentHeight + menuContainer.height
    visible: shown || slideTransform.y < contentHeight
    transform: Translate {
        id: slideTransform
        y: shown ? 0 : contentHeight
        Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
    }

    readonly property bool landscape: width > Screen.width
    property real contentHeight: buttonRow.height
    property int selectedCount: 0
    property bool shown: selectedCount > 0
    property bool hasAnyFavorites: false
    property bool allAreFavorites: false
    property bool canStack: false
    property string activeMenuType: ""

    // Page context flags
    property bool showArchive: false
    property bool isArchivePage: false
    property bool isTrashPage: false
    property bool isLockedFolderPage: false
    property bool hasSelectedOtherOwner: false

    property bool selectionHasLocal: false
    property bool selectionHasRemote: true
    property bool selectionLocalOnly: selectionHasLocal && !selectionHasRemote

    property var actions: buildActions()
    property var barActions: landscape ? actions : portraitBarActions()
    property var menuActions: {
        var result = []
        if (activeMenuType === "") return result
        for (var i = 0; i < actions.length; i++) {
            if (actions[i].menu === activeMenuType) result.push(actions[i])
        }
        return result
    }

    function makeAction(id, menu) {
        switch (id) {
        case "favorite":
            if (allAreFavorites) {
                //% "Unfavorite"
                return { id: id, icon: "image://theme/icon-m-favorite-selected", label: qsTrId("actionBar.unfavorite"), menu: menu }
            }
            //% "Favorite"
            return { id: id, icon: "image://theme/icon-m-favorite", label: qsTrId("actionBar.favorite"), menu: menu }
        case "share":
            //% "Share"
            return { id: id, icon: "image://theme/icon-m-share", label: qsTrId("actionBar.share"), menu: menu }
        case "addToAlbum":
            //% "Album"
            return { id: id, icon: "image://theme/icon-m-add", label: qsTrId("actionBar.album"), menu: menu }
        case "upload":
            //% "Upload"
            return { id: id, icon: "image://theme/icon-m-cloud-upload", label: qsTrId("actionBar.uploadAction"), menu: menu }
        case "stack":
            //% "Stack"
            return { id: id, icon: "image://theme/icon-m-levels", label: qsTrId("actionBar.stack"), menu: menu }
        case "moveToArchive":
            //% "Archive"
            return { id: id, icon: "image://theme/icon-m-file-archive-folder", label: qsTrId("actionBar.archive"), menu: menu }
        case "removeFromArchive":
            //% "Unarchive"
            return { id: id, icon: "image://theme/icon-m-file-archive-folder", label: qsTrId("actionBar.unarchive"), menu: menu }
        case "moveToLockedFolder":
            //% "Lock"
            return { id: id, icon: "image://theme/icon-m-device-lock", label: qsTrId("actionBar.lock"), menu: menu }
        case "removeFromLockedFolder":
            //% "Unlock"
            return { id: id, icon: "image://theme/icon-m-device-lock", label: qsTrId("actionBar.unlock"), menu: menu }
        case "download":
            //% "Download"
            return { id: id, icon: "image://theme/icon-m-cloud-download", label: qsTrId("actionBar.download"), menu: menu }
        case "delete":
            //% "Delete"
            return { id: id, icon: "image://theme/icon-m-delete", label: qsTrId("actionBar.delete"), menu: menu }
        case "restore":
            //% "Restore"
            return { id: id, icon: "image://theme/icon-m-backup", label: qsTrId("actionBar.restore"), menu: menu }
        }
        return { id: id, icon: "", label: "", menu: menu }
    }

    function buildActions() {
        var actions = []
        if (isTrashPage) {
            actions.push(makeAction("favorite", ""))
            actions.push(makeAction("restore", ""))
            actions.push(makeAction("delete", ""))
        } else if (isLockedFolderPage) {
            actions.push(makeAction("favorite", ""))
            actions.push(makeAction("download", ""))
            actions.push(makeAction("delete", ""))
            actions.push(makeAction("removeFromLockedFolder", ""))
        } else if (hasSelectedOtherOwner) {
            actions.push(makeAction("share", ""))
            actions.push(makeAction("addToAlbum", ""))
            actions.push(makeAction("download", "more"))
        } else if (selectionLocalOnly) {
            actions.push(makeAction("upload", ""))
            actions.push(makeAction("delete", ""))
        } else {
            actions.push(makeAction("favorite", ""))
            actions.push(makeAction("share", ""))
            actions.push(makeAction("addToAlbum", "add"))
            if (selectionHasLocal) {
                actions.push(makeAction("upload", "add"))
            }
            if (canStack) {
                actions.push(makeAction("stack", "add"))
            }
            if (showArchive && !isArchivePage) {
                actions.push(makeAction("moveToArchive", "add"))
            }
            if (isArchivePage) {
                actions.push(makeAction("removeFromArchive", "more"))
            }
            if (showArchive) {
                actions.push(makeAction("moveToLockedFolder", "add"))
            }
            actions.push(makeAction("download", "more"))
            actions.push(makeAction("delete", "more"))
        }
        return actions
    }

    function portraitBarActions() {
        var result = []
        var hasAdd = false
        var hasMore = false
        for (var i = 0; i < actions.length; i++) {
            if (actions[i].menu === "") {
                result.push(actions[i])
            } else if (actions[i].menu === "add") {
                hasAdd = true
            } else if (actions[i].menu === "more") {
                hasMore = true
            }
        }
        if (hasAdd) {
            //% "Add"
            result.push({ id: "", icon: "image://theme/icon-m-add", label: qsTrId("actionBar.add"), menu: "add", opener: true })
        }
        if (hasMore) {
            //% "More"
            result.push({ id: "", icon: "image://theme/icon-m-other", label: qsTrId("actionBar.more"), menu: "more", opener: true })
        }
        return result
    }

    function triggerAction(id) {
        switch (id) {
        case "favorite":
            if (allAreFavorites) {
                removeFromFavorites()
            } else {
                addToFavorites()
            }
            break
        case "share":
            share()
            break
        case "addToAlbum":
            addToAlbum()
            break
        case "upload":
            upload()
            break
        case "stack":
            stackSelected()
            break
        case "moveToArchive":
            moveToArchive()
            break
        case "removeFromArchive":
            removeFromArchive()
            break
        case "moveToLockedFolder":
            moveToLockedFolder()
            break
        case "removeFromLockedFolder":
            removeFromLockedFolder()
            break
        case "download":
            download()
            break
        case "delete":
            deleteSelected()
            break
        case "restore":
            restoreFromTrash()
            break
        }
    }

    function showContextMenu(menuType) {
        if (activeMenuType === menuType) {
            activeMenuType = ""
        } else {
            activeMenuType = menuType
        }
    }

    signal addToFavorites()
    signal removeFromFavorites()
    signal share()
    signal addToAlbum()
    signal stackSelected()
    signal download()
    signal deleteSelected()
    signal upload()
    signal moveToArchive()
    signal removeFromArchive()
    signal moveToLockedFolder()
    signal removeFromLockedFolder()
    signal restoreFromTrash()
    signal clearSelection()

    onShownChanged: {
        if (!shown) activeMenuType = ""
    }

    onLandscapeChanged: activeMenuType = ""

    ThemeEffect {
        id: actionFeedback
        effect: ThemeEffect.Press
    }

    // Dim background
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.top
        height: Screen.height
        color: Theme.rgba("black", 0.4)

        opacity: activeMenuType !== "" ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 150 } }

        MouseArea {
            anchors.fill: parent
            onClicked: activeMenuType = ""
        }
    }

    // Bar background
    Rectangle {
        id: barBackground
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: contentHeight
        z: 2
        gradient: Gradient {
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 1.0; color: Theme.rgba(Theme.highlightDimmerColor, 0.95) }
        }
    }

    Item {
        id: buttonBar
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: contentHeight
        z: 3

        BackgroundItem {
            id: countButton
            anchors.left: parent.left
            anchors.leftMargin: Theme.horizontalPageMargin
            anchors.verticalCenter: parent.verticalCenter
            height: Theme.itemSizeExtraSmall
            width: countRow.width + 2 * Theme.paddingLarge
            visible: landscape

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Theme.rgba(Theme.highlightDimmerColor, 0.9)
                border.width: 1
                border.color: Theme.rgba(Theme.highlightColor, 0.4)
            }

            Row {
                id: countRow
                anchors.centerIn: parent
                spacing: Theme.paddingMedium

                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: actionBar.selectedCount
                    color: Theme.highlightColor
                    font.pixelSize: Theme.fontSizeMedium
                }

                Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    source: "image://theme/icon-m-dismiss"
                    width: Theme.iconSizeSmall
                    height: Theme.iconSizeSmall
                    color: Theme.highlightColor
                }
            }

            onClicked: {
                actionFeedback.play()
                clearSelection()
            }
        }

        ActionButtonRow {
            id: buttonRow
            landscape: actionBar.landscape
            anchors.left: landscape ? countButton.right : parent.left
            anchors.leftMargin: landscape ? Theme.paddingLarge : Theme.horizontalPageMargin
            anchors.right: parent.right
            anchors.rightMargin: Theme.horizontalPageMargin
            anchors.verticalCenter: buttonBar.verticalCenter

            Repeater {
                model: actionBar.barActions

                ActionBarButton {
                    iconSource: modelData.icon
                    text: modelData.label
                    active: modelData.opener === true && activeMenuType === modelData.menu

                    onClicked: {
                        actionFeedback.play()
                        if (modelData.opener) {
                            showContextMenu(modelData.menu)
                        } else {
                            actionBar.triggerAction(modelData.id)
                        }
                    }
                }
            }
        }
    }

    Item {
        id: menuContainer
        anchors.top: barBackground.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: visibleMenu ? menuColumn.implicitHeight : 0
        clip: true
        z: 2

        property bool visibleMenu: activeMenuType !== ""

        Behavior on height {
            NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
        }

        Column {
            id: menuColumn
            anchors.left: parent.left
            anchors.right: parent.right

            Repeater {
                model: actionBar.menuActions

                BackgroundItem {
                    width: parent.width
                    height: Theme.itemSizeSmall
                    highlightedColor: Theme.rgba(Theme.highlightBackgroundColor, Theme.highlightBackgroundOpacity)

                    Label {
                        anchors.centerIn: parent
                        text: modelData.label
                        color: parent.highlighted ? Theme.highlightColor : Theme.primaryColor
                    }

                    onClicked: {
                        var id = modelData.id
                        actionFeedback.play()
                        actionBar.triggerAction(id)
                        activeMenuType = ""
                    }
                }
            }
        }
    }
}
