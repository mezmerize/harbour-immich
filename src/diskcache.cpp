#include "diskcache.h"
#include <QStandardPaths>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QDateTime>
#include <QCryptographicHash>
#include <QBuffer>
#include <QImageReader>
#include <QCoreApplication>
#include <algorithm>

DiskCache::DiskCache(const QString &subdir, const QString &suffix, qint64 maxBytes, int maxAgeDays)
    : m_suffix(suffix)
    , m_maxBytes(maxBytes)
    , m_maxAgeDays(maxAgeDays)
{
    m_dir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation) + QLatin1Char('/') + subdir;
    QDir().mkpath(m_dir);
}

QString DiskCache::pathForKey(const QString &key) const
{
    const QByteArray hex = QCryptographicHash::hash(key.toUtf8(), QCryptographicHash::Sha1).toHex();
    return m_dir + QLatin1Char('/') + QString::fromLatin1(hex) + m_suffix;
}

void DiskCache::pruneOnce()
{
    if (m_pruned.fetchAndStoreRelaxed(1))
        return;

    qint64 total = 0;
    QList<QFileInfo> files;
    const QDateTime staleBefore = QDateTime::currentDateTime().addDays(-m_maxAgeDays);
    QDirIterator it(m_dir, QStringList() << QLatin1Char('*') + m_suffix, QDir::Files, QDirIterator::NoIteratorFlags);
    while (it.hasNext()) {
        it.next();
        const QFileInfo fi = it.fileInfo();
        if (fi.lastModified() < staleBefore) {
            QFile::remove(fi.absoluteFilePath());
            continue;
        }
        total += fi.size();
        files.append(fi);
    }

    if (total <= m_maxBytes)
        return;

    std::sort(files.begin(), files.end(), [](const QFileInfo &a, const QFileInfo &b) {
        return a.lastModified() < b.lastModified();
    });
    for (const QFileInfo &fi : files) {
        if (total <= m_maxBytes)
            break;
        total -= fi.size();
        QFile::remove(fi.absoluteFilePath());
    }
}

bool DiskCache::isStale(const QFileInfo &info) const
{
    return info.lastModified().addDays(m_maxAgeDays) < QDateTime::currentDateTime();
}

QString DiskCache::tmpPath(const QString &path)
{
    return path + QStringLiteral(".tmp-") + QString::number(QCoreApplication::applicationPid())
           + QLatin1Char('-') + QString::number(m_tmpCounter.fetchAndAddRelaxed(1));
}

bool DiskCache::store(const QString &path, const QByteArray &data)
{
    const QString tmp = tmpPath(path);
    QFile file(tmp);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }
    file.write(data);
    file.close();
    QFile::remove(path);
    return QFile::rename(tmp, path);
}

bool DiskCache::storeImage(const QString &path, const QImage &img, const char *fmt, int quality)
{
    const QString tmp = tmpPath(path);
    if (!img.save(tmp, fmt, quality)) {
        QFile::remove(tmp);
        return false;
    }
    QFile::remove(path);
    return QFile::rename(tmp, path);
}

QImage decodeScaled(const QByteArray &data, const QSize &target)
{
    QBuffer buffer;
    buffer.setData(data);
    buffer.open(QIODevice::ReadOnly);
    QImageReader reader(&buffer);
    const QSize orig = reader.size();
    if (orig.isValid() && (orig.width() > target.width() || orig.height() > target.height())) {
        reader.setScaledSize(orig.scaled(target, Qt::KeepAspectRatio));
    }
    QImage img = reader.read();
    if (img.isNull()) {
        img = QImage::fromData(data);
    }
    return img;
}
