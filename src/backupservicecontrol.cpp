#include "backupservicecontrol.h"
#include "settingsmanager.h"
#include "authmanager.h"
#include <QStandardPaths>
#include <QFile>
#include <QFileInfo>
#include <QDir>
#include <QDebug>

BackupServiceControl::BackupServiceControl(SettingsManager *settingsManager, AuthManager *authManager, QObject *parent)
    : QObject(parent)
    , m_settingsManager(settingsManager)
    , m_authManager(authManager)
{
    connect(m_settingsManager, &SettingsManager::backupModeChanged, this, &BackupServiceControl::sync);
    connect(m_settingsManager, &SettingsManager::backupEnabledChanged, this, &BackupServiceControl::sync);
    connect(m_settingsManager, &SettingsManager::backupScanIntervalChanged, this, &BackupServiceControl::sync);
    connect(m_authManager, &AuthManager::isAuthenticatedChanged, this, &BackupServiceControl::sync);
    connect(m_authManager, &AuthManager::loggedOut, this, &BackupServiceControl::removeFlag);
    sync();
}

void BackupServiceControl::removeFlag()
{
    const QString path = flagFilePath();
    if (QFile::exists(path)) {
        QFile::remove(path);
    }
}

QString BackupServiceControl::flagFilePath()
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + QStringLiteral("/backup-service.enabled");
}

void BackupServiceControl::sync()
{
    const QString path = flagFilePath();
    const bool shouldRun = m_settingsManager->backupMode() == QStringLiteral("service") && m_settingsManager->backupEnabled() && m_settingsManager->backupScanInterval() > 0;

    // Auth only gates creating the flag, it is removed on logout so app startup or offline launches keep the service alive
    if (!shouldRun) {
        removeFlag();
    } else if (m_authManager->isAuthenticated()) {
        const QByteArray content = QStringLiteral("mode=service\ninterval=%1\n").arg(m_settingsManager->backupScanInterval()).toUtf8();
        QByteArray existing;
        {
            QFile file(path);
            if (file.open(QIODevice::ReadOnly)) {
                existing = file.readAll();
            }
        }
        if (existing != content) {
            QDir().mkpath(QFileInfo(path).absolutePath());
            QFile file(path);
            if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
                file.write(content);
            } else {
                qWarning() << "BackupServiceControl: Cannot write flag file:" << path;
            }
        }
    }
}
