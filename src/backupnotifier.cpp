#include "backupnotifier.h"
#include "settingsmanager.h"
#include <nemonotifications-qt5/notification.h>
#include <QGuiApplication>
#include <QDebug>

BackupNotifier::BackupNotifier(SettingsManager *settingsManager, bool requireBackground, QObject *parent)
    : QObject(parent)
    , m_settingsManager(settingsManager)
    , m_requireBackground(requireBackground)
    , m_replacesId(0)
{
}

void BackupNotifier::notifyCycle(int uploaded, int failed, bool cancelled)
{
    if (cancelled || uploaded + failed == 0 || !m_settingsManager->backupNotifications())
        return;

    if (m_requireBackground) {
        QGuiApplication *guiApp = qobject_cast<QGuiApplication*>(qApp);
        if (guiApp && guiApp->applicationState() == Qt::ApplicationActive)
            return;
    }

    //% "Backup finished"
    const QString summary = qtTrId("backupNotifier.backupFinished");
    //% "%1 uploaded, %2 failed"
    const QString body = qtTrId("backupNotifier.backupFinishedBody").arg(uploaded).arg(failed);
    publish(summary, body);
}

void BackupNotifier::notifyAuthRequired()
{
    if (!m_settingsManager->backupNotifications())
        return;

    //% "Backup paused"
    const QString summary = qtTrId("backupNotifier.authRequired");
    //% "Sign in to Immich to resume background backup"
    const QString body = qtTrId("backupNotifier.authRequiredBody");
    publish(summary, body);
}

void BackupNotifier::publish(const QString &summary, const QString &body)
{
    Notification notification;
    notification.setAppName(QStringLiteral("Immich"));
    notification.setAppIcon(QStringLiteral("harbour-immich"));
    notification.setSummary(summary);
    notification.setBody(body);
    notification.setPreviewSummary(summary);
    notification.setPreviewBody(body);
    notification.setRemoteActions(
        QVariantList() << Notification::remoteAction(QStringLiteral("default"),
        QString(), QStringLiteral("mezmerize.harbour-immich"),
        QStringLiteral("/mezmerize/harbour_immich"),
        QStringLiteral("org.freedesktop.Application"),
        QStringLiteral("Activate"), QVariantList() << QVariantMap()));
    notification.setReplacesId(m_replacesId);
    notification.publish();
    m_replacesId = notification.replacesId();
}
