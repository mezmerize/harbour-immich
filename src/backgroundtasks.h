#ifndef BACKGROUNDTASKS_H
#define BACKGROUNDTASKS_H

#include <QObject>
#include <QRunnable>
#include <QSet>
#include <QStringList>
#include <QVariantList>
#include <QHash>

class ChecksumTask : public QObject, public QRunnable
{
    Q_OBJECT

public:
    ChecksumTask(const QStringList &paths, quint64 token, const QHash<QString, QString> &known = QHash<QString, QString>(), QObject *parent = nullptr);
    void run() override;

signals:
    void completed(quint64 token, const QVariantList &entries);

private:
    QStringList m_paths;
    quint64 m_token;
    QHash<QString, QString> m_known;
};

class MediaScanTask : public QObject, public QRunnable
{
    Q_OBJECT

public:
    MediaScanTask(const QStringList &folders, const QSet<QString> &extensions, qint64 fromDateMs, quint64 token, bool countOnly = false, QObject *parent = nullptr);
    void run() override;

signals:
    void completed(quint64 token, const QVariantList &files);
    void counted(quint64 token, int count);

private:
    QStringList m_folders;
    QSet<QString> m_extensions;
    qint64 m_fromDateMs;
    quint64 m_token;
    bool m_countOnly;
};

#endif // BACKGROUNDTASKS_H
