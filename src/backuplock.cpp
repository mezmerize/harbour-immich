#include "backuplock.h"
#include <QDir>
#include <QFileInfo>
#include <fcntl.h>
#include <unistd.h>
#include <sys/file.h>

BackupLock::BackupLock(const QString &path)
    : m_path(path)
    , m_fd(-1)
{
}

BackupLock::~BackupLock()
{
    release();
}

bool BackupLock::tryAcquire()
{
    if (m_fd >= 0)
        return true;

    QDir().mkpath(QFileInfo(m_path).absolutePath());
    int fd = ::open(m_path.toUtf8().constData(), O_RDWR | O_CREAT | O_CLOEXEC, 0600);
    if (fd < 0)
        return false;
    if (::flock(fd, LOCK_EX | LOCK_NB) != 0) {
        ::close(fd);
        return false;
    }
    m_fd = fd;
    return true;
}

void BackupLock::release()
{
    if (m_fd < 0)
        return;
    ::flock(m_fd, LOCK_UN);
    ::close(m_fd);
    m_fd = -1;
}

bool BackupLock::isHeld() const
{
    return m_fd >= 0;
}
