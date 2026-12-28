#ifndef SERVERPRESENCECHECK_H
#define SERVERPRESENCECHECK_H

#include <QObject>
#include <QString>
#include <QStringList>
#include <QHash>
#include <QSet>
#include <QVariantList>
#include <QJsonArray>

class ImmichApi;
class BackupDatabase;

class ServerPresenceCheck : public QObject
{
    Q_OBJECT
public:
    ServerPresenceCheck(ImmichApi *api, BackupDatabase *db, QObject *parent = nullptr);
    void start(const QStringList &paths);
    void cancel();
    bool running() const { return m_running; }

    // Results of the last finished run
    const QHash<QString, QString> &matched() const { return m_matched; } // path -> remoteAssetId
    QHash<QString, QString> unmatched() const; // path -> checksum
    const QSet<QString> &seen() const { return m_seen; }
    int succeededBatches() const { return m_batchesSucceeded; }
    int failedBatches() const { return m_batchesFailed; }

signals:
    void finished();

private slots:
    void onChecksumsDone(quint64 token, const QVariantList &entries);
    void onBulkUploadCheckCompleted(const QJsonArray &results, const QString &token);
    void onBulkUploadCheckFailed(const QString &token);

private:
    void finish();

    ImmichApi *m_api;
    BackupDatabase *m_db;
    QString m_token;
    quint64 m_runId;
    bool m_running;
    QHash<QString, QString> m_checksums;
    QHash<QString, QString> m_deviceIdToPath;
    QHash<QString, QString> m_matched;
    QSet<QString> m_seen;
    int m_batchesPending;
    int m_batchesSucceeded;
    int m_batchesFailed;
};

#endif
