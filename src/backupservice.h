#ifndef BACKUPSERVICE_H
#define BACKUPSERVICE_H

#include <QObject>
#include <QString>

class SettingsManager;
class SecureStorage;
class AuthManager;
class BackupManager;
class BackupNotifier;
class BackgroundActivity;
class QFileSystemWatcher;
class QDBusServiceWatcher;
class QNetworkConfigurationManager;
class QTimer;

class BackupService : public QObject
{
    Q_OBJECT

public:
    explicit BackupService(SettingsManager *settingsManager, SecureStorage *secureStorage, AuthManager *authManager, BackupManager *backupManager, BackupNotifier *notifier, QObject *parent = nullptr);

private slots:
    void onWake();
    void onFlagChanged(const QString &path);
    void onAppRegistered(const QString &service);
    void onAppUnregistered(const QString &service);
    void ensureReady();
    void startCycle();
    void onCycleFinished(int uploaded, int failed, bool cancelled);
    void onAuthFailed();
    void sleep();

private:
    void applyFrequency();
    void skipWakeup(const QString &reason);

    SettingsManager *m_settings;
    SecureStorage *m_secureStorage;
    AuthManager *m_authManager;
    BackupManager *m_backupManager;
    BackupNotifier *m_notifier;
    BackgroundActivity *m_activity;
    QFileSystemWatcher *m_flagWatcher;
    QDBusServiceWatcher *m_appWatcher;
    QNetworkConfigurationManager *m_netConfig;
    QTimer *m_readyTimer;
    QTimer *m_safetyTimer;
    bool m_appRunning;
    bool m_waitingReady;
    bool m_inCycle;
    bool m_authNotified;
};

#endif // BACKUPSERVICE_H
