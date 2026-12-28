#include "serverpresencecheck.h"
#include "immichapi.h"
#include "backupdatabase.h"
#include "backgroundtasks.h"
#include "assetdatabase.h"
#include <QThread>
#include <QThreadPool>
#include <QTimer>
#include <QFileInfo>
#include <QJsonObject>
#include <QSqlQuery>

static const int BATCH_SIZE = 500;

static QHash<QString, QString> knownChecksums(const QStringList &paths, BackupDatabase *db)
{
    const QSet<QString> pathSet = QSet<QString>::fromList(paths);
    QHash<QString, QString> known;

    const QHash<QString, BackupDatabase::FileRecord> records = db->allRecords();
    for (const QString &path : paths) {
        const auto it = records.constFind(path);
        if (it != records.constEnd() && !it->checksum.isEmpty()) {
            const QFileInfo fi(path);
            if (fi.exists() && fi.size() == it->size && fi.lastModified().toMSecsSinceEpoch() == it->modified) {
                known.insert(path, it->checksum);
            }
        }
    }

    AssetDatabase *assets = AssetDatabase::instance();
    if (assets && assets->thread() == QThread::currentThread()) {
        QSqlQuery q(assets->db());
        if (q.exec(QStringLiteral("SELECT path, checksum, size, mtime FROM local_asset WHERE checksum IS NOT NULL"))) {
            while (q.next()) {
                const QString path = q.value(0).toString();
                if (!pathSet.contains(path) || known.contains(path)) {
                    continue;
                }
                const QFileInfo fi(path);
                if (fi.exists() && fi.size() == q.value(2).toLongLong() && fi.lastModified().toMSecsSinceEpoch() == q.value(3).toLongLong()) {
                    const QString hex = QString::fromLatin1(QByteArray::fromBase64(q.value(1).toString().toLatin1()).toHex());
                    if (!hex.isEmpty()) {
                        known.insert(path, hex);
                    }
                }
            }
        }
    }
    return known;
}

ServerPresenceCheck::ServerPresenceCheck(ImmichApi *api, BackupDatabase *db, QObject *parent)
    : QObject(parent)
    , m_api(api)
    , m_db(db)
    , m_runId(0)
    , m_running(false)
    , m_batchesPending(0)
    , m_batchesSucceeded(0)
    , m_batchesFailed(0)
{
    if (m_api) {
        connect(m_api, &ImmichApi::bulkUploadCheckCompleted, this, &ServerPresenceCheck::onBulkUploadCheckCompleted);
        connect(m_api, &ImmichApi::bulkUploadCheckFailed, this, &ServerPresenceCheck::onBulkUploadCheckFailed);
    }
}

void ServerPresenceCheck::start(const QStringList &paths)
{
    cancel();
    m_running = true;
    m_checksums.clear();
    m_deviceIdToPath.clear();
    m_matched.clear();
    m_seen.clear();
    m_batchesPending = 0;
    m_batchesSucceeded = 0;
    m_batchesFailed = 0;

    const quint64 runId = ++m_runId;
    m_token = QStringLiteral("presence-%1-%2").arg(reinterpret_cast<quintptr>(this)).arg(runId);
    ChecksumTask *task = new ChecksumTask(paths, runId, knownChecksums(paths, m_db));
    connect(task, &ChecksumTask::completed, this, &ServerPresenceCheck::onChecksumsDone);
    QThreadPool::globalInstance()->start(task);
}

void ServerPresenceCheck::cancel()
{
    ++m_runId;
    m_running = false;
}

void ServerPresenceCheck::onChecksumsDone(quint64 token, const QVariantList &entries)
{
    if (token != m_runId || !m_running)
        return;

    m_db->setChecksums(entries);

    QJsonArray allAssets;
    for (const QVariant &v : entries) {
        const QVariantMap e = v.toMap();
        const QString path = e[QStringLiteral("path")].toString();
        const QString checksum = e[QStringLiteral("checksum")].toString();
        if (checksum.isEmpty())
            continue;
        m_checksums.insert(path, checksum);
        const QString deviceAssetId = BackupDatabase::makeDeviceAssetId(QFileInfo(path).fileName(), e[QStringLiteral("modified")].toLongLong());
        m_deviceIdToPath.insert(deviceAssetId, path);

        QJsonObject asset;
        asset[QStringLiteral("id")] = deviceAssetId;
        asset[QStringLiteral("checksum")] = checksum;
        allAssets.append(asset);
    }

    if (allAssets.isEmpty()) {
        m_running = false;
        const quint64 runId = m_runId;
        QTimer::singleShot(0, this, [this, runId]() {
            if (runId == m_runId)
                emit finished();
        });
        return;
    }

    for (int i = 0; i < allAssets.size(); i += BATCH_SIZE) {
        QJsonArray batch;
        for (int j = i; j < qMin(i + BATCH_SIZE, allAssets.size()); j++) {
            batch.append(allAssets[j]);
        }
        m_batchesPending++;
        m_api->bulkUploadCheck(batch, m_token);
    }
}

void ServerPresenceCheck::onBulkUploadCheckCompleted(const QJsonArray &results, const QString &token)
{
    if (token != m_token || !m_running)
        return;

    for (const QJsonValue &val : results) {
        const QJsonObject result = val.toObject();
        const QString deviceAssetId = result[QStringLiteral("id")].toString();
        const QString path = m_deviceIdToPath.value(deviceAssetId);
        if (path.isEmpty())
            continue;
        m_seen.insert(path);
        if (result[QStringLiteral("action")].toString() == QLatin1String("reject")) {
            m_matched.insert(path, result[QStringLiteral("assetId")].toString());
        }
    }

    m_batchesSucceeded++;
    m_batchesPending--;
    if (m_batchesPending <= 0) {
        finish();
    }
}

void ServerPresenceCheck::onBulkUploadCheckFailed(const QString &token)
{
    if (token != m_token || !m_running)
        return;

    qWarning() << "ServerPresenceCheck: Bulk upload check batch failed";
    m_batchesFailed++;
    m_batchesPending--;
    if (m_batchesPending <= 0) {
        finish();
    }
}

void ServerPresenceCheck::finish()
{
    m_running = false;
    emit finished();
}

QHash<QString, QString> ServerPresenceCheck::unmatched() const
{
    QHash<QString, QString> result;
    for (auto it = m_checksums.constBegin(); it != m_checksums.constEnd(); ++it) {
        if (!m_matched.contains(it.key())) {
            result.insert(it.key(), it.value());
        }
    }
    return result;
}
