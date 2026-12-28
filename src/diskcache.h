#ifndef DISKCACHE_H
#define DISKCACHE_H

#include <QString>
#include <QByteArray>
#include <QAtomicInt>
#include <QImage>
#include <QSize>

class QFileInfo;

class DiskCache
{
public:
    DiskCache(const QString &subdir, const QString &suffix, qint64 maxBytes, int maxAgeDays);
    QString dir() const { return m_dir; }
    QString pathForKey(const QString &key) const;
    void pruneOnce();
    bool isStale(const QFileInfo &info) const;
    bool store(const QString &path, const QByteArray &data);
    bool storeImage(const QString &path, const QImage &img, const char *fmt, int quality);

private:
    QString tmpPath(const QString &path);

    QString m_dir;
    QString m_suffix;
    qint64 m_maxBytes;
    int m_maxAgeDays;
    QAtomicInt m_pruned;
    QAtomicInt m_tmpCounter;
};

QImage decodeScaled(const QByteArray &data, const QSize &target);

#endif
