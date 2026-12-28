#include "backupdatabase.h"
#include <QSqlQuery>
#include <QSqlError>
#include <QStandardPaths>
#include <QDir>
#include <QFileInfo>
#include <QDebug>
#include <QDateTime>
#include <QVariantMap>

BackupDatabase::BackupDatabase(QObject *parent)
    : QObject(parent)
{
}

BackupDatabase::~BackupDatabase()
{
    if (m_db.isOpen()) {
        m_db.close();
    }
}

bool BackupDatabase::initialize()
{
    QString dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dataDir);
    QString dbPath = dataDir + "/backup.db";

    m_db = QSqlDatabase::addDatabase("QSQLITE", "backup_connection");
    m_db.setDatabaseName(dbPath);

    if (!m_db.open()) {
        qWarning() << "BackupDatabase: Failed to open database:" << m_db.lastError().text();
        return false;
    }

    qInfo() << "BackupDatabase: Opened database at" << dbPath;

    QSqlQuery pragma(m_db);
    pragma.exec("PRAGMA journal_mode=WAL");
    pragma.exec("PRAGMA synchronous=NORMAL");
    pragma.exec("PRAGMA busy_timeout=5000");

    if (!createTables()) {
        return false;
    }

    QSqlQuery version(m_db);
    version.exec("PRAGMA user_version");
    const int userVersion = version.next() ? version.value(0).toInt() : 0;
    if (userVersion < 1) {
        bool hasChecksum = false;
        QSqlQuery info(m_db);
        info.exec("PRAGMA table_info(backup_files)");
        while (info.next()) {
            if (info.value(1).toString() == QLatin1String("checksum")) {
                hasChecksum = true;
                break;
            }
        }
        if (!hasChecksum) {
            QSqlQuery(m_db).exec("ALTER TABLE backup_files ADD COLUMN checksum TEXT DEFAULT ''");
        }
        QSqlQuery(m_db).exec("PRAGMA user_version = 1");
    }

    // Remove DeletedOnServer status
    QSqlQuery(m_db).exec("DELETE FROM backup_files WHERE status = 4");
    return true;
}

bool BackupDatabase::createTables()
{
    QSqlQuery query(m_db);

    bool ok = query.exec("CREATE TABLE IF NOT EXISTS backup_files ("
       " id INTEGER PRIMARY KEY AUTOINCREMENT,"
       " file_path TEXT UNIQUE NOT NULL,"
       " file_name TEXT NOT NULL,"
       " file_size INTEGER NOT NULL,"
       " file_modified INTEGER NOT NULL,"
       " device_asset_id TEXT NOT NULL,"
       " remote_asset_id TEXT DEFAULT '',"
       " status INTEGER DEFAULT 0,"
       " last_attempt INTEGER DEFAULT 0,"
       " error_message TEXT DEFAULT '',"
       " checksum TEXT DEFAULT '',"
       " created_at INTEGER NOT NULL"
       ")"
   );

    if (!ok) {
        qWarning() << "BackupDatabase: Failed to create table:" << query.lastError().text();
        return false;
    }

    // Indexes for common queries
    query.exec("CREATE INDEX IF NOT EXISTS idx_status ON backup_files(status)");
    query.exec("CREATE INDEX IF NOT EXISTS idx_remote_asset ON backup_files(remote_asset_id)");
    query.exec("CREATE INDEX IF NOT EXISTS idx_device_asset ON backup_files(device_asset_id)");

    qInfo() << "BackupDatabase: Tables initialized";
    return true;
}

QString BackupDatabase::makeDeviceAssetId(const QString &fileName, qint64 lastModifiedMs)
{
    return QString("%1-%2").arg(fileName).arg(lastModifiedMs);
}

bool BackupDatabase::insertFile(const QString &filePath, qint64 fileSize, qint64 fileModified, Status status, const QString &remoteAssetId, bool replace, const QString &checksum)
{
    QFileInfo fi(filePath);
    QString deviceAssetId = makeDeviceAssetId(fi.fileName(), fileModified);
    const qint64 now = QDateTime::currentMSecsSinceEpoch();

    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("%1 INTO backup_files"
       " (file_path, file_name, file_size, file_modified, device_asset_id,"
       " remote_asset_id, status, last_attempt, checksum, created_at)"
       " VALUES (:path, :name, :size, :modified, :deviceId, :remoteId, :status, :attempt, :checksum, :created)")
       .arg(replace ? QStringLiteral("INSERT OR REPLACE") : QStringLiteral("INSERT OR IGNORE")));
    query.bindValue(":path", filePath);
    query.bindValue(":name", fi.fileName());
    query.bindValue(":size", fileSize);
    query.bindValue(":modified", fileModified);
    query.bindValue(":deviceId", deviceAssetId);
    query.bindValue(":remoteId", remoteAssetId.isNull() ? QString("") : remoteAssetId);
    query.bindValue(":status", static_cast<int>(status));
    query.bindValue(":attempt", status == BackedUp || replace ? now : 0);
    query.bindValue(":checksum", checksum.isNull() ? QString("") : checksum);
    query.bindValue(":created", now);

    if (!query.exec()) {
        qWarning() << "BackupDatabase: Failed to insert file:" << query.lastError().text();
        return false;
    }
    return replace || query.numRowsAffected() > 0;
}

bool BackupDatabase::hasFile(const QString &filePath) const
{
    QSqlQuery query(m_db);
    query.prepare("SELECT 1 FROM backup_files WHERE file_path = :path LIMIT 1");
    query.bindValue(":path", filePath);
    query.exec();
    return query.next();
}

bool BackupDatabase::isBackedUpUnchanged(const QString &filePath, qint64 fileSize, qint64 fileModified) const
{
    QSqlQuery query(m_db);
    query.prepare("SELECT 1 FROM backup_files WHERE file_path = :path AND status = :status AND file_size = :size AND file_modified = :modified LIMIT 1");
    query.bindValue(":path", filePath);
    query.bindValue(":status", static_cast<int>(BackedUp));
    query.bindValue(":size", fileSize);
    query.bindValue(":modified", fileModified);
    query.exec();
    return query.next();
}

bool BackupDatabase::removeFile(const QString &filePath)
{
    QSqlQuery query(m_db);
    query.prepare("DELETE FROM backup_files WHERE file_path = :path");
    query.bindValue(":path", filePath);
    return query.exec();
}

static void readRecords(QSqlQuery &query, QHash<QString, BackupDatabase::FileRecord> &records)
{
    while (query.next()) {
        BackupDatabase::FileRecord r;
        r.size = query.value(1).toLongLong();
        r.modified = query.value(2).toLongLong();
        r.status = query.value(3).toInt();
        r.remoteAssetId = query.value(4).toString();
        r.checksum = query.value(5).toString();
        records.insert(query.value(0).toString(), r);
    }
}

QHash<QString, BackupDatabase::FileRecord> BackupDatabase::allRecords() const
{
    QHash<QString, FileRecord> records;
    QSqlQuery query(m_db);
    query.exec("SELECT file_path, file_size, file_modified, status, remote_asset_id, checksum FROM backup_files");
    readRecords(query, records);
    return records;
}

QHash<QString, BackupDatabase::FileRecord> BackupDatabase::recordsWithPrefix(const QString &pathPrefix) const
{
    QHash<QString, FileRecord> records;
    QSqlQuery query(m_db);
    query.prepare("SELECT file_path, file_size, file_modified, status, remote_asset_id, checksum FROM backup_files WHERE file_path >= :lo AND file_path < :hi");
    query.bindValue(":lo", pathPrefix);
    query.bindValue(":hi", pathPrefix + QLatin1Char('0'));
    query.exec();
    readRecords(query, records);
    return records;
}

bool BackupDatabase::setStatus(const QString &filePath, Status status, const QString &remoteAssetId, const QString &errorMessage)
{
    QSqlQuery query(m_db);

    if (!remoteAssetId.isEmpty()) {
        query.prepare("UPDATE backup_files SET status = :status, remote_asset_id = :remoteId, last_attempt = :attempt, error_message = :error WHERE file_path = :path");
        query.bindValue(":remoteId", remoteAssetId);
    } else {
        query.prepare("UPDATE backup_files SET status = :status, last_attempt = :attempt, error_message = :error WHERE file_path = :path");
    }

    query.bindValue(":status", static_cast<int>(status));
    query.bindValue(":attempt", QDateTime::currentMSecsSinceEpoch());
    query.bindValue(":error", errorMessage);
    query.bindValue(":path", filePath);

    if (!query.exec()) {
        qWarning() << "BackupDatabase: Failed to update status:" << query.lastError().text();
        return false;
    }
    return true;
}

void BackupDatabase::setChecksums(const QVariantList &entries)
{
    m_db.transaction();
    QSqlQuery query(m_db);
    query.prepare("UPDATE backup_files SET checksum = :checksum WHERE file_path = :path AND file_size = :size AND file_modified = :modified");
    for (const QVariant &v : entries) {
        const QVariantMap e = v.toMap();
        query.bindValue(":checksum", e.value(QStringLiteral("checksum")).toString());
        query.bindValue(":path", e.value(QStringLiteral("path")).toString());
        query.bindValue(":size", e.value(QStringLiteral("size")).toLongLong());
        query.bindValue(":modified", e.value(QStringLiteral("modified")).toLongLong());
        query.exec();
        query.finish();
    }
    if (!m_db.commit()) {
        qWarning() << "BackupDatabase: Failed checksum batch commit:" << m_db.lastError().text();
        m_db.rollback();
    }
}

BackupDatabase::Status BackupDatabase::fileStatus(const QString &filePath) const
{
    QSqlQuery query(m_db);
    query.prepare("SELECT status FROM backup_files WHERE file_path = :path LIMIT 1");
    query.bindValue(":path", filePath);
    query.exec();
    if (query.next()) {
        return static_cast<Status>(query.value(0).toInt());
    }
    return Pending;
}

QStringList BackupDatabase::pendingFiles(int limit) const
{
    QStringList files;
    QSqlQuery query(m_db);
    query.prepare("SELECT file_path FROM backup_files WHERE status = :status ORDER BY created_at ASC LIMIT :limit");
    query.bindValue(":status", static_cast<int>(Pending));
    query.bindValue(":limit", limit);
    query.exec();
    while (query.next()) {
        files.append(query.value(0).toString());
    }
    return files;
}

QStringList BackupDatabase::failedFiles() const
{
    QStringList files;
    QSqlQuery query(m_db);
    query.prepare("SELECT file_path FROM backup_files WHERE status = :status ORDER BY last_attempt ASC");
    query.bindValue(":status", static_cast<int>(Failed));
    query.exec();
    while (query.next()) {
        files.append(query.value(0).toString());
    }
    return files;
}

QHash<int, int> BackupDatabase::countsByStatus() const
{
    QHash<int, int> counts;
    QSqlQuery query(m_db);
    query.exec("SELECT status, COUNT(*) FROM backup_files GROUP BY status");
    while (query.next()) {
        counts.insert(query.value(0).toInt(), query.value(1).toInt());
    }
    return counts;
}

QSet<QString> BackupDatabase::allBackedUpRemoteAssetIds() const
{
    QSet<QString> ids;
    QSqlQuery query(m_db);
    query.prepare("SELECT remote_asset_id FROM backup_files WHERE status = :status AND remote_asset_id != ''");
    query.bindValue(":status", static_cast<int>(BackedUp));
    query.exec();
    while (query.next()) {
        ids.insert(query.value(0).toString());
    }
    return ids;
}

QString BackupDatabase::remoteAssetIdForFile(const QString &filePath) const
{
    QSqlQuery query(m_db);
    query.prepare("SELECT remote_asset_id FROM backup_files WHERE file_path = :path LIMIT 1");
    query.bindValue(":path", filePath);
    query.exec();
    if (query.next()) {
        return query.value(0).toString();
    }
    return QString();
}

bool BackupDatabase::removeByRemoteAssetIds(const QStringList &ids)
{
    if (ids.isEmpty()) return false;
    m_db.transaction();
    bool removed = false;
    QSqlQuery query(m_db);
    query.prepare("DELETE FROM backup_files WHERE remote_asset_id = :id");
    for (const QString &id : ids) {
        query.bindValue(":id", id);
        query.exec();
        removed = removed || query.numRowsAffected() > 0;
        query.finish();
    }
    m_db.commit();
    return removed;
}

int BackupDatabase::removeMissingRemoteAssets(const QSet<QString> &existingIds, qint64 olderThanMs)
{
    m_db.transaction();
    QSqlQuery query(m_db);
    query.exec(QStringLiteral("CREATE TEMP TABLE IF NOT EXISTS recon_ids (id TEXT PRIMARY KEY)"));
    query.exec(QStringLiteral("DELETE FROM recon_ids"));
    query.prepare(QStringLiteral("INSERT OR IGNORE INTO recon_ids (id) VALUES (?)"));
    for (const QString &id : existingIds) {
        query.addBindValue(id);
        query.exec();
        query.finish();
    }

    QSqlQuery del(m_db);
    del.prepare(QStringLiteral("DELETE FROM backup_files WHERE status = :status AND remote_asset_id != '' AND remote_asset_id NOT IN (SELECT id FROM recon_ids) AND last_attempt < :older"));
    del.bindValue(QStringLiteral(":status"), static_cast<int>(BackedUp));
    del.bindValue(QStringLiteral(":older"), olderThanMs);
    if (!del.exec()) {
        qWarning() << "BackupDatabase: reconciliation delete failed:" << del.lastError().text();
        m_db.rollback();
        return 0;
    }
    const int removed = del.numRowsAffected();
    query.exec(QStringLiteral("DROP TABLE recon_ids"));
    m_db.commit();
    return removed;
}

bool BackupDatabase::resetFile(const QString &filePath, bool clearChecksum)
{
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("UPDATE backup_files SET status = :status, error_message = ''%1 WHERE file_path = :path").arg(clearChecksum ? QStringLiteral(", checksum = ''") : QString()));
    query.bindValue(":status", static_cast<int>(Pending));
    query.bindValue(":path", filePath);
    return query.exec();
}

int BackupDatabase::resetStuckUploads()
{
    QSqlQuery query(m_db);
    query.prepare("UPDATE backup_files SET status = :status WHERE status = :uploading");
    query.bindValue(":status", static_cast<int>(Pending));
    query.bindValue(":uploading", static_cast<int>(Uploading));
    query.exec();
    return query.numRowsAffected();
}

bool BackupDatabase::beginBatch()
{
    return m_db.transaction();
}

bool BackupDatabase::commitBatch()
{
    if (!m_db.commit()) {
        qWarning() << "BackupDatabase: Failed batch commit:" << m_db.lastError().text();
        m_db.rollback();
        return false;
    }
    return true;
}

bool BackupDatabase::clearAll()
{
    QSqlQuery query(m_db);
    if (!query.exec("DELETE FROM backup_files")) {
        qWarning() << "BackupDatabase: Failed to clear database:" << query.lastError().text();
        return false;
    }
    qInfo() << "BackupDatabase: Database cleared";
    return true;
}
