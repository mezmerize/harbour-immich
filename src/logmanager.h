#ifndef LOGMANAGER_H
#define LOGMANAGER_H

#include <QObject>
#include <QStringList>
#include <QMutex>
#include <QDateTime>
#include <QFile>
#include <QTimer>
#include <QTextStream>

class LogManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QStringList logs READ logs NOTIFY logsChanged)
    Q_PROPERTY(int count READ count NOTIFY logsChanged)

public:
    static LogManager *instance();
    explicit LogManager(QObject *parent = nullptr, const QString &baseName = QString());
    ~LogManager() override;

    QStringList logs() const;
    int count() const;

    Q_INVOKABLE void clear();
    Q_INVOKABLE QString previousLogContents() const;

    void addEntry(const QString &entry, QtMsgType type = QtDebugMsg);

    static void messageHandler(QtMsgType type, const QMessageLogContext &context, const QString &msg);

signals:
    void logsChanged();

private slots:
    void scheduleEmit();
    void scheduleFlush();
    void flushLog();

private:
    void initLogFile(const QString &baseName);

    static LogManager *s_instance;
    QStringList m_logs;
    mutable QMutex m_mutex;
    int m_maxEntries;
    QFile m_logFile;
    QTextStream m_logStream;
    QString m_logFilePath;
    QString m_previousLogPath;
    QTimer m_emitTimer;
    QTimer m_flushTimer;
    bool m_pendingEmit;
};

#endif
