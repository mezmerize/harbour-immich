#ifndef BACKUPSERVICECONTROL_H
#define BACKUPSERVICECONTROL_H

#include <QObject>
#include <QString>

class SettingsManager;
class AuthManager;

class BackupServiceControl : public QObject
{
    Q_OBJECT

public:
    explicit BackupServiceControl(SettingsManager *settingsManager, AuthManager *authManager, QObject *parent = nullptr);

    static QString flagFilePath();

private slots:
    void sync();
    void removeFlag();

private:
    SettingsManager *m_settingsManager;
    AuthManager *m_authManager;
};

#endif // BACKUPSERVICECONTROL_H
