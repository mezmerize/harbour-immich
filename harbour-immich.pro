TARGET = harbour-immich

CONFIG += sailfishapp link_pkgconfig
QT += network multimedia sql
PKGCONFIG += sailfishsecrets sailfishapp
INCLUDEPATH += /usr/include/Sailfish

CONFIG(release, debug|release): DEFINES += QT_NO_DEBUG_OUTPUT

harbour {
    DEFINES += HARBOUR_BUILD
}

!harbour {
    QT += dbus
    PKGCONFIG += keepalive nemonotifications-qt5
    SOURCES += src/appactivationadaptor.cpp \
        src/backupservice.cpp \
        src/backupservicecontrol.cpp \
        src/backupnotifier.cpp
    HEADERS += src/appactivationadaptor.h \
        src/backupservice.h \
        src/backupservicecontrol.h \
        src/backupnotifier.h

    systemd.files = systemd/harbour-immich-backup.service \
        systemd/harbour-immich-backup.path
    systemd.path = /usr/lib/systemd/user
    INSTALLS += systemd

    dbusservice.files = dbus/mezmerize.harbour-immich.service
    dbusservice.path = /usr/share/dbus-1/services
    INSTALLS += dbusservice

    DISTFILES += systemd/harbour-immich-backup.service \
        systemd/harbour-immich-backup.path \
        dbus/mezmerize.harbour-immich.service
}

SOURCES += src/harbour-immich.cpp \
    src/albumfiltermodel.cpp \
    src/assetdatabase.cpp \
    src/syncengine.cpp \
    src/localmediaindex.cpp \
    src/backgroundtasks.cpp \
    src/backupdatabase.cpp \
    src/backuplock.cpp \
    src/backupmanager.cpp \
    src/clientcertmanager.cpp \
    src/devicefoldermodel.cpp \
    src/immichapi.cpp \
    src/authmanager.cpp \
    src/logmanager.cpp \
    src/memoriesmodel.cpp \
    src/oauthmanager.cpp \
    src/peoplemodel.cpp \
    src/securestorage.cpp \
    src/albummodel.cpp \
    src/settingsmanager.cpp \
    src/imageprovider.cpp \
    src/exifreader.cpp \
    src/localthumbnailprovider.cpp \
    src/thumbhashprovider.cpp \
    src/timelinemodel.cpp \
    src/videocontroller.cpp \
    src/diskcache.cpp \
    src/resyncscheduler.cpp \
    src/serverpresencecheck.cpp

HEADERS += \
    src/albumfiltermodel.h \
    src/assetdatabase.h \
    src/syncengine.h \
    src/localmediaindex.h \
    src/backgroundtasks.h \
    src/backupdatabase.h \
    src/backuplock.h \
    src/backupmanager.h \
    src/clientcertmanager.h \
    src/dateutils.h \
    src/devicefoldermodel.h \
    src/immichapi.h \
    src/authmanager.h \
    src/logmanager.h \
    src/memoriesmodel.h \
    src/oauthmanager.h \
    src/peoplemodel.h \
    src/securestorage.h \
    src/albummodel.h \
    src/settingsmanager.h \
    src/imageprovider.h \
    src/exifparser.h \
    src/exifreader.h \
    src/localthumbnailprovider.h \
    src/thumbhashprovider.h \
    src/timelinemodel.h \
    src/videocontroller.h \
    src/diskcache.h \
    src/networkutils.h \
    src/resyncscheduler.h \
    src/serverpresencecheck.h

icons.files = \
    icons/cover-icon.png \
    icons/loading-icon.svg \
    icons/loading-mono-icon.svg \
    icons/logo-main.svg
icons.path = $$PREFIX/share/$${TARGET}/icons
INSTALLS += icons

DISTFILES += qml/harbour-immich.qml \
    qml/components/ActionBarButton.qml \
    qml/components/ActionButtonRow.qml \
    qml/components/AlbumFilterBar.qml \
    qml/components/AssetGridItem.qml \
    qml/components/AssetViewer.qml \
    qml/components/AssetInfoPeek.qml \
    qml/components/EditPersonDialog.qml \
    qml/components/EditSharedLinkDialog.qml \
    qml/components/EmptyState.qml \
    qml/components/FilterBar.qml \
    qml/components/FilterHelper.js \
    qml/components/HeroHeader.qml \
    qml/components/HeroImageRotator.qml \
    qml/components/InitialAvatar.qml \
    qml/components/DismissDragBackdrop.qml \
    qml/components/DownloadFolderDialog.qml \
    qml/components/FilterablePickerDialog.qml \
    qml/components/LoadingIndicator.qml \
    qml/components/MemoriesBar.qml \
    qml/components/MemoriesFilterBar.qml \
    qml/components/NotificationBanner.qml \
    qml/components/PeoplePickerDialog.qml \
    qml/components/PersonAvatar.qml \
    qml/components/PinPad.qml \
    qml/components/QRCode.qml \
    qml/components/ScrollToTopButton.qml \
    qml/components/SelectedCountButton.qml \
    qml/components/SelectionActionBar.qml \
    qml/components/SharedLinksHelper.js \
    qml/components/TimelineAssetPage.qml \
    qml/components/TimelineGrid.qml \
    qml/components/TimelineHelper.js \
    qml/components/UserPickerDialog.qml \
    qml/components/VideoPlayer.qml \
    qml/components/ZoomSwipeArea.qml \
    qml/cover/CoverPage.qml \
    qml/pages/AlbumInfoPage.qml \
    qml/pages/AlbumPickerPage.qml \
    qml/pages/AlbumShareDetailPage.qml \
    qml/pages/AssetDetailPage.qml \
    qml/pages/AssetInfoPage.qml \
    qml/pages/ClientCertPage.qml \
    qml/pages/ClusterGroupInviteDialog.qml \
    qml/pages/ClusterGroupPage.qml \
    qml/pages/ClusterMemberAccessPage.qml \
    qml/pages/DeviceAssetDetailPage.qml \
    qml/pages/DeviceAssetInfoPage.qml \
    qml/pages/DeviceFolderPage.qml \
    qml/pages/EditAlbumDialog.qml \
    qml/pages/EditAssetDialog.qml \
    qml/pages/FavoritesPage.qml \
    qml/pages/FolderPickerPage.qml \
    qml/pages/IndividualShareDetailPage.qml \
    qml/pages/LogViewerPage.qml \
    qml/pages/MemoriesPage.qml \
    qml/pages/MemoryDetailPage.qml \
    qml/pages/OAuthPage.qml \
    qml/pages/PartnerAssetsPage.qml \
    qml/pages/PartnersPage.qml \
    qml/pages/SearchResultsPage.qml \
    qml/pages/ServerPage.qml \
    qml/pages/LoginPage.qml \
    qml/pages/OnThisDevicePage.qml \
    qml/pages/AlbumsPage.qml \
    qml/pages/AlbumDetailPage.qml \
    qml/pages/ArchivedPage.qml \
    qml/pages/FoldersPage.qml \
    qml/pages/LibraryPage.qml \
    qml/pages/LockedFolderPage.qml \
    qml/pages/PeoplePage.qml \
    qml/pages/PersonAccessPage.qml \
    qml/pages/PersonDetailPage.qml \
    qml/pages/PinCodePage.qml \
    qml/pages/PlaceDetailPage.qml \
    qml/pages/PlacesPage.qml \
    qml/pages/SearchPage.qml \
    qml/pages/SettingsPage.qml \
    qml/pages/SharePage.qml \
    qml/pages/ShareResultPage.qml \
    qml/pages/SharedLinksPage.qml \
    qml/pages/StackDetailPage.qml \
    qml/pages/TimelinePage.qml \
    qml/pages/TrashPage.qml \
    qml/pages/UploadPage.qml \
    qml/pages/UploadPickerPage.qml \
    icons/cover-icon.png \
    rpm/harbour-immich.spec \
    translations/*.ts \
    harbour-immich.desktop

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

CONFIG += sailfishapp_i18n sailfishapp_i18n_idbased

TRANSLATIONS += translations/harbour-immich-cs.ts \
                translations/harbour-immich-de.ts \
                translations/harbour-immich-en.ts \
                translations/harbour-immich-fr.ts \
                translations/harbour-immich-it.ts \
                translations/harbour-immich-nb_NO.ts \
                translations/harbour-immich-nl.ts \
                translations/harbour-immich-sv.ts

lupdate_only {
    SOURCES += qml/*.qml \
               qml/pages/*.qml \
               qml/cover/*.qml \
               qml/components/*.js \
               qml/components/*.qml
}
