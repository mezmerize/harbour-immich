#ifndef BACKUPLOCK_H
#define BACKUPLOCK_H

#include <QString>

class BackupLock
{
public:
    explicit BackupLock(const QString &path);
    ~BackupLock();

    bool tryAcquire();
    void release();
    bool isHeld() const;

private:
    QString m_path;
    int m_fd;
};

#endif // BACKUPLOCK_H
