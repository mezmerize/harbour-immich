#ifdef QT_QML_DEBUG
#include <QtQuick>
#endif

#include <sailfishapp.h>
#include <QGuiApplication>
#include <QQuickView>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTranslator>
#include <QLocalServer>
#include <QLocalSocket>
#include <QTimer>
#include <QDateTime>
#include <QElapsedTimer>
#include <QJsonArray>
#include <QLocale>
#ifndef HARBOUR_BUILD
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#endif
#include <QtQml>
#include "authmanager.h"
#include "oauthmanager.h"
#ifndef HARBOUR_BUILD
#include "appactivationadaptor.h"
#include "backupservicecontrol.h"
#include "backupnotifier.h"
#include "backupservice.h"
#endif
#include "immichapi.h"
#include "albummodel.h"
#include "albumfiltermodel.h"
#include "timelinemodel.h"
#include "settingsmanager.h"
#include "securestorage.h"
#include "clientcertmanager.h"
#include "imageprovider.h"
#include "localthumbnailprovider.h"
#include "thumbhashprovider.h"
#include "logmanager.h"
#include "backupmanager.h"
#include "assetdatabase.h"
#include "syncengine.h"
#include "localmediaindex.h"
#include "memoriesmodel.h"
#include "peoplemodel.h"
#include "videocontroller.h"
#include "devicefoldermodel.h"
#include "resyncscheduler.h"

static const qint64 ACTIVATE_SYNC_MIN_INTERVAL_MS = 60 * 1000; // skip sync/scan when the app reactivates right after a finished sync
static const qint64 RECONCILE_INTERVAL_MS = 24LL * 60 * 60 * 1000; // reconcile backup records with the server at most once a day

#ifndef HARBOUR_BUILD
static void forwardActivationUrl(const QString &serviceName, const QString &url)
{
    QStringList uris;
    if (!url.isEmpty())
        uris.append(url);

    QDBusMessage call = QDBusMessage::createMethodCall(serviceName, QStringLiteral("/mezmerize/harbour_immich"), QStringLiteral("mezmerize.harbour_immich"), QStringLiteral("openUrl"));
    call.setArguments(QVariantList() << QVariant::fromValue(uris));
    QDBusConnection::sessionBus().call(call, QDBus::Block, 1000);
}
#endif

struct CoreServices {
    SettingsManager *settings;
    SecureStorage *secureStorage;
    ClientCertManager *clientCert;
    QNetworkAccessManager *network;
    AuthManager *auth;
    ImmichApi *api;
    BackupManager *backup;
};

static CoreServices createCoreServices(QCoreApplication *app, bool headless)
{
    CoreServices s;

    s.settings = new SettingsManager(app);

    const QString language = s.settings->language();
    const QLocale appLocale = language.isEmpty() ? QLocale::system() : QLocale(language);
    QLocale::setDefault(appLocale);

    QTranslator *translator = new QTranslator(app);
    const QString translationsDir = SailfishApp::pathTo("translations").toLocalFile();
    if (!translator->load(appLocale, "harbour-immich", "-", translationsDir)) {
        translator->load("harbour-immich-en", translationsDir);
    }
    app->installTranslator(translator);

    s.secureStorage = new SecureStorage(app);
    s.secureStorage->setHeadless(headless);
    s.clientCert = new ClientCertManager(s.secureStorage, app);
    ClientCertManager *clientCertManager = s.clientCert;

    QObject::connect(s.secureStorage, &SecureStorage::initialized, s.clientCert, [clientCertManager]() {
        clientCertManager->applyStoredCertificate();
    });

    s.network = new TlsNetworkAccessManager(app);

    s.auth = new AuthManager(s.secureStorage, s.network, app);
    AuthManager *authManager = s.auth;
    QObject::connect(s.auth, &AuthManager::serverUrlChanged, s.clientCert, [clientCertManager, authManager]() {
        clientCertManager->setServerUrl(authManager->serverUrl());
    });

    s.api = new ImmichApi(s.auth, s.network, app);
    s.api->setSettingsManager(s.settings);

    s.backup = new BackupManager(s.auth, s.settings, s.api, s.network, app);
    s.backup->setHeadless(headless);
    s.backup->initialize();

    return s;
}

#ifndef HARBOUR_BUILD
static int runBackupService(int argc, char *argv[])
{
    QCoreApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("mezmerize"));
    app.setApplicationName(QStringLiteral("harbour-immich"));

    new LogManager(&app, QStringLiteral("backup-service"));
    qInstallMessageHandler(LogManager::messageHandler);

    CoreServices core = createCoreServices(&app, true);

    BackupNotifier *notifier = new BackupNotifier(core.settings, false, &app);
    new BackupService(core.settings, core.secureStorage, core.auth, core.backup, notifier, &app);

    return app.exec();
}
#endif

int main(int argc, char *argv[])
{
#ifndef HARBOUR_BUILD
    if (qgetenv("HARBOUR_IMMICH_BACKUP_SERVICE") == "1") return runBackupService(argc, argv);
#endif

    // Hacky way to fix video streaming issues on HTTP
    constexpr int gstPlayFlagBuffering = 0x100;
    qputenv("QT_GSTREAMER_PLAYBIN_FLAGS", QByteArray::number(qgetenv("QT_GSTREAMER_PLAYBIN_FLAGS").toInt() | gstPlayFlagBuffering));
    QGuiApplication *app = SailfishApp::application(argc, argv);
    app->setOrganizationName("mezmerize");
    app->setApplicationName("harbour-immich");

#ifndef HARBOUR_BUILD
    // Check for URL scheme activation argument (app.immich:///oauth-callback?...)
    QString activationUrl;
    for (int i = 1; i < argc; ++i) {
        QString arg = QString::fromUtf8(argv[i]);
        if (arg.startsWith(QStringLiteral("app.immich"))) {
            activationUrl = arg;
            break;
        }
    }

    const QString serviceName = QStringLiteral("mezmerize.harbour-immich");
    QDBusConnection sessionBus = QDBusConnection::sessionBus();
    if (sessionBus.isConnected() && sessionBus.interface()->isServiceRegistered(serviceName)) {
        forwardActivationUrl(serviceName, activationUrl);
        return 0;
    }
#endif

    LogManager *logManager = new LogManager(app);
    qInstallMessageHandler(LogManager::messageHandler);

    QQuickView *view = SailfishApp::createView();

    AssetDatabase *assetDatabase = new AssetDatabase(app);
    assetDatabase->initialize();

    CoreServices core = createCoreServices(app, false);
    SettingsManager *settingsManager = core.settings;
    SecureStorage *secureStorage = core.secureStorage;
    ClientCertManager *clientCertManager = core.clientCert;
    AuthManager *authManager = core.auth;
    ImmichApi *immichApi = core.api;
    BackupManager *backupManager = core.backup;

    OAuthManager *oauthManager = new OAuthManager(authManager, app);

#ifndef HARBOUR_BUILD
    new MaemoActivationAdaptor(oauthManager);
    new FreedesktopApplicationAdaptor(oauthManager);
    if (sessionBus.isConnected()) {
        sessionBus.registerObject(QStringLiteral("/mezmerize/harbour_immich"), oauthManager, QDBusConnection::ExportAdaptors);
        if (!sessionBus.registerService(serviceName)) {
            if (sessionBus.interface()->isServiceRegistered(serviceName)) {
                forwardActivationUrl(serviceName, activationUrl);
                return 0;
            }
            qWarning() << "Failed to register D-Bus service mezmerize.harbour-immich:" << sessionBus.lastError().message();
        }
    } else {
        qWarning() << "No session bus connection, URL activation unavailable";
    }

    if (!activationUrl.isEmpty()) {
        QTimer::singleShot(0, [oauthManager, activationUrl]() {
            oauthManager->handleCallbackUrl(activationUrl);
        });
    }
#endif
    qmlRegisterType<AlbumFilterModel>("harbour.immich.models", 1, 0, "AlbumFilterModel");
    qmlRegisterType<DeviceFolderModel>("harbour.immich.models", 1, 0, "DeviceFolderModel");
    qmlRegisterType<MemoriesModel>("harbour.immich.models", 1, 0, "MemoriesModel");
    qmlRegisterType<PeopleModel>("harbour.immich.models", 1, 0, "PeopleModel");
    qmlRegisterType<TimelineModel>("harbour.immich.models", 1, 0, "TimelineModel");
    qmlRegisterType<VideoController>("harbour.immich.media", 1, 0, "VideoController");

    AlbumModel *albumModel = new AlbumModel(authManager, app);
    TimelineModel *timelineModel = new TimelineModel(app);

#ifndef HARBOUR_BUILD
    new BackupServiceControl(settingsManager, authManager, app);
    BackupNotifier *backupNotifier = new BackupNotifier(settingsManager, true, app);
    QObject::connect(backupManager, &BackupManager::backupCycleFinished, backupNotifier, &BackupNotifier::notifyCycle);
#endif

    SyncEngine *syncEngine = new SyncEngine(authManager, assetDatabase, app);
    QObject::connect(authManager, &AuthManager::loginSucceeded, syncEngine, &SyncEngine::sync);
    QObject::connect(authManager, &AuthManager::isAuthenticatedChanged, assetDatabase, [authManager, assetDatabase, albumModel]() {
        if (!authManager->isAuthenticated()) {
            assetDatabase->clearSyncedData();
            albumModel->loadAlbums(QJsonArray());
        }
    });

    LocalMediaIndex *localMediaIndex = new LocalMediaIndex(backupManager, settingsManager, assetDatabase, app);
    QObject::connect(syncEngine, &SyncEngine::syncFinished, backupManager, [backupManager, assetDatabase, syncEngine, authManager](bool ok, bool) {
        if (!ok || !authManager->isAuthenticated()) {
            return;
        }
        const qint64 lastReconcile = assetDatabase->metaValue(QStringLiteral("last_reconcile_ms")).toLongLong();
        const qint64 now = QDateTime::currentMSecsSinceEpoch();
        if (syncEngine->lastSyncWasFullReset() || now - lastReconcile >= RECONCILE_INTERVAL_MS) {
            assetDatabase->setMetaValue(QStringLiteral("last_reconcile_ms"), QString::number(now));
            backupManager->reconcileWithServer(assetDatabase->ownRemoteAssetIds(), syncEngine->syncStartedAtMs());
        }
    });
    QObject::connect(settingsManager, &SettingsManager::backupFoldersChanged, localMediaIndex, &LocalMediaIndex::scan);
    QObject::connect(settingsManager, &SettingsManager::showDeviceMediaOnTimelineChanged, localMediaIndex, &LocalMediaIndex::scan);
    QObject::connect(backupManager, &BackupManager::localMediaChanged, localMediaIndex, &LocalMediaIndex::scan);
    QObject::connect(backupManager, &BackupManager::mediaTypesReadyChanged, localMediaIndex, &LocalMediaIndex::scan);
    QObject::connect(authManager, &AuthManager::loginSucceeded, localMediaIndex, &LocalMediaIndex::scan);
    QObject::connect(immichApi, &ImmichApi::favoritesToggled, assetDatabase, [assetDatabase](const QStringList &ids, bool fav) {
        assetDatabase->patchRemoteAssets(ids, QStringLiteral("is_favorite"), fav ? 1 : 0);
    });
    QObject::connect(immichApi, &ImmichApi::assetVisibilityChanged, assetDatabase, [assetDatabase](const QStringList &ids, const QString &visibility) {
        assetDatabase->patchRemoteAssets(ids, QStringLiteral("visibility"), visibility);
    });
    QObject::connect(immichApi, &ImmichApi::assetsDeleted, assetDatabase, [assetDatabase](const QStringList &ids, bool force) {
        if (force) {
            assetDatabase->deleteRemoteAssets(ids);
        } else {
            assetDatabase->patchRemoteAssets(ids, QStringLiteral("deleted_at"), QDateTime::currentDateTimeUtc().toString(QStringLiteral("yyyy-MM-dd'T'HH:mm:ss.zzz'Z'")));
        }
    });
    QObject::connect(immichApi, &ImmichApi::trashRestored, assetDatabase, [assetDatabase](const QStringList &ids) {
        assetDatabase->patchRemoteAssets(ids, QStringLiteral("deleted_at"), QVariant());
    });
    QObject::connect(immichApi, &ImmichApi::allTrashRestored, assetDatabase, [assetDatabase]() {
        assetDatabase->restoreAllTrashedRemoteAssets();
    });
    QObject::connect(immichApi, &ImmichApi::trashEmptied, assetDatabase, [assetDatabase]() {
        assetDatabase->clearTrashedRemoteAssets();
    });
    QObject::connect(immichApi, &ImmichApi::assetsAddedToAlbum, assetDatabase, [assetDatabase](const QString &albumId, const QStringList &ids) {
        assetDatabase->addAlbumAssets(albumId, ids);
    });
    QObject::connect(immichApi, &ImmichApi::assetsRemovedFromAlbum, assetDatabase, [assetDatabase](const QString &albumId, const QStringList &ids) {
        assetDatabase->removeAlbumAssets(albumId, ids);
    });
    QObject::connect(immichApi, &ImmichApi::partnerCreated, assetDatabase, [assetDatabase](const QString &userId) {
        assetDatabase->upsertPartner(assetDatabase->metaValue(QStringLiteral("current_user_id")), userId, false);
    });
    QObject::connect(immichApi, &ImmichApi::partnerRemoved, assetDatabase, [assetDatabase](const QString &userId) {
        assetDatabase->removePartner(assetDatabase->metaValue(QStringLiteral("current_user_id")), userId);
    });
    QObject::connect(immichApi, &ImmichApi::partnerUpdated, assetDatabase, [assetDatabase](const QString &userId, bool inTimeline) {
        assetDatabase->upsertPartner(userId, assetDatabase->metaValue(QStringLiteral("current_user_id")), inTimeline);
    });

    ResyncScheduler *resyncScheduler = new ResyncScheduler(syncEngine, app);
    static const char *const resyncSignals[] = {
        "assetsAddedToAlbum", "assetsRemovedFromAlbum", "albumCreated", "albumUpdated", "albumRemoved", "memoryUpdated", "uploadAllComplete", "favoritesToggled",
        "assetVisibilityChanged", "assetsDeleted", "trashRestored", "allTrashRestored", "trashEmptied", "assetUpdated", "personUpdated", "partnerCreated",
        "partnerRemoved", "partnerUpdated", "usersAddedToAlbum", "albumUserRoleUpdated", "albumUserRemoved", "stackCreated", "stackDeleted", "clusterGroupJoined",
        "clusterGroupLeft", "clusterGroupPeopleRegenerated", "peopleUnshared"
    };
    const QMetaMethod queueSlot = resyncScheduler->metaObject()->method(
        resyncScheduler->metaObject()->indexOfSlot("queue()"));
    const QMetaObject *apiMeta = immichApi->metaObject();
    for (const char *name : resyncSignals) {
        bool found = false;
        for (int i = 0; i < apiMeta->methodCount(); ++i) {
            const QMetaMethod m = apiMeta->method(i);
            if (m.methodType() == QMetaMethod::Signal && m.name() == name) {
                QObject::connect(immichApi, m, resyncScheduler, queueSlot);
                found = true;
                break;
            }
        }
        if (!found) {
            qWarning() << "Resync signal not found:" << name;
        }
    }
    QObject::connect(backupManager, &BackupManager::fileBackedUp, resyncScheduler, &ResyncScheduler::queue);
    QObject::connect(immichApi, &ImmichApi::stackCreated, assetDatabase, &AssetDatabase::applyStack);
    QObject::connect(immichApi, &ImmichApi::stackDeleted, assetDatabase, &AssetDatabase::removeStack);
    QObject::connect(app, &QGuiApplication::applicationStateChanged, syncEngine, [syncEngine, localMediaIndex](Qt::ApplicationState state) {
        if (state == Qt::ApplicationActive
            && !syncEngine->syncing()
            && QDateTime::currentMSecsSinceEpoch() - syncEngine->lastFinishedMs() >= ACTIVATE_SYNC_MIN_INTERVAL_MS) {
            syncEngine->sync();
            localMediaIndex->scan();
        }
    });
    QObject::connect(immichApi, &ImmichApi::assetUploaded, [backupManager](const QString &assetId, const QString &filePath, const QString &) {
        backupManager->registerManualUpload(filePath, assetId);
    });
    QObject::connect(syncEngine, &SyncEngine::remoteAssetsDeleted, backupManager, &BackupManager::handleServerDeletions);

    // Register custom image provider for authenticated image loading
    view->engine()->addImageProvider(QLatin1String("immich"), new ImmichImageProvider(authManager, settingsManager));
    view->engine()->addImageProvider(QLatin1String("thumbhash"), new ThumbhashProvider());
    view->engine()->addImageProvider(QLatin1String("localthumbnail"), new LocalThumbnailProvider());

    QObject::connect(immichApi, &ImmichApi::albumsReceived, albumModel, &AlbumModel::loadAlbums);

    // Timeline model connections
    timelineModel->setUserId(authManager->userId());
    timelineModel->setContext(QStringLiteral("timeline"));
    timelineModel->setBackupManager(backupManager);
    QObject::connect(authManager, &AuthManager::userIdChanged, [authManager, timelineModel]() {
        timelineModel->setUserId(authManager->userId());
    });

    view->rootContext()->setContextProperty("authManager", authManager);
    view->rootContext()->setContextProperty("oauthManager", oauthManager);
    view->rootContext()->setContextProperty("immichApi", immichApi);
    view->rootContext()->setContextProperty("albumModel", albumModel);
    view->rootContext()->setContextProperty("timelineModel", timelineModel);
    view->rootContext()->setContextProperty("settingsManager", settingsManager);
    view->rootContext()->setContextProperty("secureStorage", secureStorage);
    view->rootContext()->setContextProperty("clientCertManager", clientCertManager);
    view->rootContext()->setContextProperty("logManager", logManager);
    view->rootContext()->setContextProperty("backupManager", backupManager);
    view->rootContext()->setContextProperty("syncEngine", syncEngine);
    view->rootContext()->setContextProperty("assetDatabase", assetDatabase);
#ifndef HARBOUR_BUILD
    view->rootContext()->setContextProperty("backupServiceAvailable", true);
#else
    view->rootContext()->setContextProperty("backupServiceAvailable", false);
#endif

    view->setSource(SailfishApp::pathTo("qml/harbour-immich.qml"));
    view->show();

    secureStorage->initialize();

    return app->exec();
}
