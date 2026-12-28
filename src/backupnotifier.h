#ifndef BACKUPNOTIFIER_H
#define BACKUPNOTIFIER_H

#include <QObject>

class SettingsManager;

class BackupNotifier : public QObject
{
    Q_OBJECT

public:
    explicit BackupNotifier(SettingsManager *settingsManager, bool requireBackground, QObject *parent = nullptr);

public slots:
    void notifyCycle(int uploaded, int failed, bool cancelled);
    void notifyAuthRequired();

private:
    void publish(const QString &summary, const QString &body);

    SettingsManager *m_settingsManager;
    bool m_requireBackground;
    uint m_replacesId;
};

#endif // BACKUPNOTIFIER_H
