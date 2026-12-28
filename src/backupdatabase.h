#ifndef BACKUPDATABASE_H
#define BACKUPDATABASE_H

#include <QObject>
#include <QSqlDatabase>
#include <QHash>
#include <QStringList>
#include <QSet>
#include <QVariantList>

class BackupDatabase : public QObject
{
    Q_OBJECT

public:
    enum Status {
        Pending = 0,
        Uploading = 1,
        BackedUp = 2,
        Failed = 3
    };
    Q_ENUM(Status)

    struct FileRecord {
        qint64 size;
        qint64 modified;
        int status;
        QString remoteAssetId;
        QString checksum;
    };

    explicit BackupDatabase(QObject *parent = nullptr);
    ~BackupDatabase();

    bool initialize();

    // File tracking
    bool insertFile(const QString &filePath, qint64 fileSize, qint64 fileModified, Status status, const QString &remoteAssetId = QString(), bool replace = false, const QString &checksum = QString());
    bool hasFile(const QString &filePath) const;
    bool isBackedUpUnchanged(const QString &filePath, qint64 fileSize, qint64 fileModified) const;
    bool removeFile(const QString &filePath);

    QHash<QString, FileRecord> allRecords() const;
    QHash<QString, FileRecord> recordsWithPrefix(const QString &pathPrefix) const;

    // Status updates
    bool setStatus(const QString &filePath, Status status, const QString &remoteAssetId = QString(), const QString &errorMessage = QString());
    Status fileStatus(const QString &filePath) const;
    void setChecksums(const QVariantList &entries);

    // Queries
    QStringList pendingFiles(int limit = 100) const;
    QStringList failedFiles() const;
    QHash<int, int> countsByStatus() const;

    // Remote asset
    QSet<QString> allBackedUpRemoteAssetIds() const;
    QString remoteAssetIdForFile(const QString &filePath) const;

    // Server deletion
    bool removeByRemoteAssetIds(const QStringList &ids);
    int removeMissingRemoteAssets(const QSet<QString> &existingIds, qint64 olderThanMs);

    static QString makeDeviceAssetId(const QString &fileName, qint64 lastModifiedMs);

    // Retry failed uploads
    bool resetFile(const QString &filePath, bool clearChecksum = false);

    // Issue during upload - back to pending
    int resetStuckUploads();

    // Batched writes; do not nest around removeByRemoteAssetIds/removeMissingRemoteAssets
    bool beginBatch();
    bool commitBatch();

    // Database management
    bool clearAll();

private:
    QSqlDatabase m_db;
    bool createTables();
};

#endif
