#include "backupservice.h"
#include "backupservicecontrol.h"
#include "settingsmanager.h"
#include "securestorage.h"
#include "authmanager.h"
#include "backupmanager.h"
#include "backupnotifier.h"
#include <keepalive/backgroundactivity.h>
#include <QFileSystemWatcher>
#include <QDBusServiceWatcher>
#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusReply>
#include <QNetworkConfigurationManager>
#include <QTimer>
#include <QFile>
#include <QCoreApplication>
#include <QDebug>
#include <QSocketNotifier>
#include <signal.h>
#include <sys/socket.h>
#include <unistd.h>

static int s_signalFds[2] = {-1, -1};

static void quitSignalHandler(int)
{
    if (s_signalFds[0] >= 0) {
        char c = 0;
        ::write(s_signalFds[0], &c, 1);
    }
}

static const int READY_TIMEOUT_MS = 2 * 60 * 1000;
static const int CYCLE_SAFETY_MS = 60 * 60 * 1000;
static const int MIN_BATTERY_PERCENT = 15;

BackupService::BackupService(SettingsManager *settingsManager, SecureStorage *secureStorage, AuthManager *authManager, BackupManager *backupManager, BackupNotifier *notifier, QObject *parent)
    : QObject(parent)
    , m_settings(settingsManager)
    , m_secureStorage(secureStorage)
    , m_authManager(authManager)
    , m_backupManager(backupManager)
    , m_notifier(notifier)
    , m_activity(new BackgroundActivity(this))
    , m_flagWatcher(new QFileSystemWatcher(this))
    , m_appWatcher(new QDBusServiceWatcher(QStringLiteral("mezmerize.harbour-immich"), QDBusConnection::sessionBus(), QDBusServiceWatcher::WatchForRegistration | QDBusServiceWatcher::WatchForUnregistration, this))
    , m_netConfig(new QNetworkConfigurationManager(this))
    , m_readyTimer(new QTimer(this))
    , m_safetyTimer(new QTimer(this))
    , m_appRunning(false)
    , m_waitingReady(false)
    , m_inCycle(false)
    , m_authNotified(false)
{
    const QString flagPath = BackupServiceControl::flagFilePath();
    if (QFile::exists(flagPath)) {
        m_flagWatcher->addPath(flagPath);
    } else {
        qInfo() << "BackupService: Flag file missing at startup, exiting";
        QTimer::singleShot(0, qApp, &QCoreApplication::quit);
    }
    connect(m_flagWatcher, &QFileSystemWatcher::fileChanged, this, &BackupService::onFlagChanged);
    connect(m_appWatcher, &QDBusServiceWatcher::serviceRegistered, this, &BackupService::onAppRegistered);
    connect(m_appWatcher, &QDBusServiceWatcher::serviceUnregistered, this, &BackupService::onAppUnregistered);
    if (QDBusConnection::sessionBus().isConnected()) {
        m_appRunning = QDBusConnection::sessionBus().interface()->isServiceRegistered(QStringLiteral("mezmerize.harbour-immich")).value();
    }

    m_readyTimer->setInterval(READY_TIMEOUT_MS);
    m_readyTimer->setSingleShot(true);
    connect(m_readyTimer, &QTimer::timeout, this, [this]() {
        qInfo() << "BackupService: Readiness timed out, going back to sleep";
        sleep();
    });

    m_safetyTimer->setInterval(CYCLE_SAFETY_MS);
    m_safetyTimer->setSingleShot(true);
    connect(m_safetyTimer, &QTimer::timeout, this, [this]() {
        qInfo() << "BackupService: Exceeded 60 minutes, cancelling";
        m_backupManager->cancelBackup();
        sleep();
    });

    connect(m_secureStorage, &SecureStorage::initialized, this, [this]() {
        if (m_waitingReady) {
            m_authManager->checkStoredCredentials();
        }
    });
    connect(m_secureStorage, &SecureStorage::error, this, [this](const QString &message) {
        if (m_waitingReady) {
            qWarning() << "BackupService: Secure storage error:" << message;
            sleep();
        }
    });
    connect(m_authManager, &AuthManager::loginSucceeded, this, [this]() {
        if (m_waitingReady) {
            m_backupManager->startBackup();
        }
    });
    connect(m_authManager, &AuthManager::loginFailed, this, [this](const QString &error) {
        if (m_waitingReady) {
            if (m_secureStorage->lastErrorCode() != 0) {
                qWarning() << "BackupService: Secrets unavailable (" << m_secureStorage->lastErrorCode() << m_secureStorage->lastErrorMessage() << "), retrying at next wake";
                sleep();
            } else if (error.isEmpty()) {
                onAuthFailed();
            } else {
                qInfo() << "BackupService: Login failed:" << error;
                sleep();
            }
        }
    });
    connect(m_backupManager, &BackupManager::engineBusy, this, [this]() {
        if (m_waitingReady) {
            skipWakeup(QStringLiteral("app holds the backup engine"));
        }
    });
    connect(m_backupManager, &BackupManager::headlessReady, this, [this]() {
        if (m_waitingReady) {
            startCycle();
        }
    });
    connect(m_backupManager, &BackupManager::runningChanged, this, [this]() {
        if (m_waitingReady && !m_backupManager->running()) {
            sleep();
        }
    });
    connect(m_backupManager, &BackupManager::backupCycleFinished, this, &BackupService::onCycleFinished);
    connect(m_backupManager, &BackupManager::authFailed, this, &BackupService::onAuthFailed);
    connect(m_settings, &SettingsManager::backupEnabledChanged, this, [this]() {
        if (!m_settings->backupEnabled()) {
            qInfo() << "BackupService: Backup auto-disabled, removing flag file";
            QFile::remove(BackupServiceControl::flagFilePath());
            QCoreApplication::quit();
        }
    });

    connect(m_activity, &BackgroundActivity::running, this, &BackupService::onWake);

    if (::socketpair(AF_UNIX, SOCK_STREAM, 0, s_signalFds) == 0) {
        struct sigaction sa;
        sa.sa_handler = quitSignalHandler;
        sigemptyset(&sa.sa_mask);
        sa.sa_flags = SA_RESTART;
        ::sigaction(SIGTERM, &sa, nullptr);
        ::sigaction(SIGINT, &sa, nullptr);

        QSocketNotifier *notifier = new QSocketNotifier(s_signalFds[1], QSocketNotifier::Read, this);
        connect(notifier, &QSocketNotifier::activated, this, [this](int fd) {
            char c;
            ::read(fd, &c, 1);
            qInfo() << "BackupService: Signal received, stopping";
            m_backupManager->stopBackup();
            QCoreApplication::quit();
        });
    }

    applyFrequency();
    m_activity->wait();
}

void BackupService::applyFrequency()
{
    const int minutes = m_settings->backupScanInterval();
    BackgroundActivity::Frequency frequency;
    if (minutes <= 30) {
        frequency = BackgroundActivity::ThirtyMinutes;
    } else if (minutes <= 60) {
        frequency = BackgroundActivity::OneHour;
    } else if (minutes <= 240) {
        frequency = BackgroundActivity::FourHours;
    } else {
        frequency = BackgroundActivity::EightHours;
    }
    m_activity->setWakeupFrequency(frequency);
}

void BackupService::onFlagChanged(const QString &path)
{
    if (!QFile::exists(path)) {
        qInfo() << "BackupService: Flag file removed, exiting";
        m_backupManager->stopBackup();
        QCoreApplication::quit();
        return;
    }

    m_settings->reload();
    applyFrequency();
    if (!m_flagWatcher->files().contains(path)) {
        m_flagWatcher->addPath(path);
    }
    if (m_activity->isWaiting()) {
        m_activity->wait();
    }
}

void BackupService::onAppRegistered(const QString &service)
{
    Q_UNUSED(service);
    qInfo() << "BackupService: App started, stopping schedule";
    m_appRunning = true;
    sleep();
}

void BackupService::onAppUnregistered(const QString &service)
{
    Q_UNUSED(service);
    qInfo() << "BackupService: App closed, resuming schedule";
    m_appRunning = false;
    if (!m_inCycle && !m_waitingReady && !m_activity->isWaiting()) {
        m_activity->wait();
    }
}

void BackupService::skipWakeup(const QString &reason)
{
    qInfo() << "BackupService: Wakeup skipped -" << reason;
    sleep();
}

void BackupService::onWake()
{
    m_settings->reload();

    if (!QFile::exists(BackupServiceControl::flagFilePath()) || !m_settings->backupEnabled() || m_settings->backupMode() != QStringLiteral("service") || m_settings->backupScanInterval() <= 0) {
        skipWakeup(QStringLiteral("backup service disabled"));
        return;
    }
    if (m_appRunning) {
        skipWakeup(QStringLiteral("app is running"));
        return;
    }
    if (!m_netConfig->isOnline()) {
        skipWakeup(QStringLiteral("network is offline"));
        return;
    }
    if (m_settings->backupOnlyWhileCharging() && !BackupManager::isCharging()) {
        skipWakeup(QStringLiteral("not charging"));
        return;
    }
    if (!m_backupManager->isOnWifi() && !m_settings->backupPhotosOnCellular() && !m_settings->backupVideosOnCellular()) {
        skipWakeup(QStringLiteral("network conditions"));
        return;
    }
    const int battery = BackupManager::batteryCapacity();
    if (!BackupManager::isCharging() && battery >= 0 && battery <= MIN_BATTERY_PERCENT) {
        skipWakeup(QStringLiteral("low battery"));
        return;
    }

    ensureReady();
}

void BackupService::ensureReady()
{
    m_waitingReady = true;
    m_readyTimer->start();

    // After a 401 the cached token is stale, so check stored credentials instead of retrying
    if (m_authManager->isAuthenticated() && !m_authNotified) {
        m_backupManager->startBackup();
    } else {
        m_secureStorage->initialize();
    }
}

void BackupService::startCycle()
{
    m_waitingReady = false;
    m_readyTimer->stop();
    m_inCycle = true;
    m_safetyTimer->start();

    m_backupManager->reloadState();
    m_backupManager->scanNow();

    if (!m_backupManager->backgroundActive()) {
        qInfo() << "BackupService: Scan did not start, going back to sleep";
        sleep();
    }
}

void BackupService::onCycleFinished(int uploaded, int failed, bool cancelled)
{
    if (!m_inCycle)
        return;

    m_inCycle = false;
    m_safetyTimer->stop();
    m_notifier->notifyCycle(uploaded, failed, cancelled);
    if (!cancelled) {
        m_authNotified = false;
    }
    qInfo() << "BackupService: Finished -" << uploaded << "uploaded," << failed << "failed";
    sleep();
}

void BackupService::onAuthFailed()
{
    if (!m_authNotified) {
        m_notifier->notifyAuthRequired();
        m_authNotified = true;
    }
    sleep();
}

void BackupService::sleep()
{
    m_waitingReady = false;
    m_inCycle = false;
    m_readyTimer->stop();
    m_safetyTimer->stop();
    m_backupManager->stopBackup();
    m_activity->wait();
}
