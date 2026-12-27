#include "logmanager.h"
#include <QMutexLocker>
#include <QThread>
#include <QMetaObject>
#include <QStandardPaths>
#include <QDir>
#include <QTextStream>

LogManager *LogManager::s_instance = nullptr;

LogManager *LogManager::instance()
{
    return s_instance;
}

LogManager::LogManager(QObject *parent, const QString &baseName)
    : QObject(parent)
    , m_maxEntries(1000)
    , m_pendingEmit(false)
{
    s_instance = this;
    m_emitTimer.setSingleShot(true);
    m_emitTimer.setInterval(100);
    connect(&m_emitTimer, &QTimer::timeout, this, [this]() {
        m_pendingEmit = false;
        emit logsChanged();
    });
    m_flushTimer.setSingleShot(true);
    m_flushTimer.setInterval(1000);
    connect(&m_flushTimer, &QTimer::timeout, this, &LogManager::flushLog);
    initLogFile(baseName);
}

LogManager::~LogManager()
{
    flushLog();
}

void LogManager::initLogFile(const QString &baseName)
{
    QString dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dataDir);

    if (baseName.isEmpty()) {
        m_logFilePath = dataDir + QStringLiteral("/current.log");
        m_previousLogPath = dataDir + QStringLiteral("/previous.log");
    } else {
        m_logFilePath = dataDir + QLatin1Char('/') + baseName + QStringLiteral(".log");
        m_previousLogPath = dataDir + QLatin1Char('/') + baseName + QStringLiteral("-previous.log");
    }

    // Rotate current.log to previous.log
    if (QFile::exists(m_logFilePath)) {
        QFile::remove(m_previousLogPath);
        QFile::rename(m_logFilePath, m_previousLogPath);
    }

    m_logFile.setFileName(m_logFilePath);
    if (m_logFile.open(QIODevice::WriteOnly | QIODevice::Append | QIODevice::Text)) {
        m_logStream.setDevice(&m_logFile);
    }
}

QStringList LogManager::logs() const
{
    QMutexLocker locker(&m_mutex);
    return m_logs;
}

int LogManager::count() const
{
    QMutexLocker locker(&m_mutex);
    return m_logs.size();
}

void LogManager::clear()
{
    {
        QMutexLocker locker(&m_mutex);
        m_logs.clear();
    }
    m_emitTimer.stop();
    m_pendingEmit = false;
    emit logsChanged();
}

void LogManager::addEntry(const QString &entry, QtMsgType type)
{
    {
        QMutexLocker locker(&m_mutex);
        m_logs.append(entry);
        while (m_logs.size() > m_maxEntries) {
            m_logs.removeFirst();
        }
        if (m_logFile.isOpen()) {
            m_logStream << entry << "\n";
            if (type >= QtWarningMsg) {
                m_logStream.flush();
            }
        }
    }
    if (type < QtWarningMsg) {
        if (QThread::currentThread() != thread()) {
            QMetaObject::invokeMethod(this, "scheduleFlush", Qt::QueuedConnection);
        } else {
            scheduleFlush();
        }
    }
    // Throttle notifications
    if (QThread::currentThread() != thread()) {
        QMetaObject::invokeMethod(this, "scheduleEmit", Qt::QueuedConnection);
        return;
    }
    scheduleEmit();
}

void LogManager::scheduleFlush()
{
    if (!m_flushTimer.isActive()) {
        m_flushTimer.start();
    }
}

void LogManager::flushLog()
{
    QMutexLocker locker(&m_mutex);
    m_logStream.flush();
}

void LogManager::scheduleEmit()
{
    if (!m_pendingEmit) {
        m_pendingEmit = true;
        m_emitTimer.start();
    }
}

QString LogManager::previousLogContents() const
{
    QFile file(m_previousLogPath);
    if (!file.exists() || !file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return QString();
    }
    return QString::fromUtf8(file.readAll());
}

void LogManager::messageHandler(QtMsgType type, const QMessageLogContext &, const QString &msg)
{
    QString level;
    switch (type) {
    case QtDebugMsg:    level = QStringLiteral("DBG"); break;
    case QtInfoMsg:     level = QStringLiteral("INF"); break;
    case QtWarningMsg:  level = QStringLiteral("WRN"); break;
    case QtCriticalMsg: level = QStringLiteral("ERR"); break;
    case QtFatalMsg:    level = QStringLiteral("FTL"); break;
    }

    QString timestamp = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss.zzz"));
    QString entry = QStringLiteral("[%1] %2: %3").arg(timestamp, level, msg);

#ifndef QT_NO_DEBUG_OUTPUT
    fprintf(stderr, "%s\n", entry.toLocal8Bit().constData());
#endif

    if (s_instance) {
        s_instance->addEntry(entry, type);
    }
}
