#ifndef RESYNCSCHEDULER_H
#define RESYNCSCHEDULER_H

#include <QObject>
#include <QTimer>
#include <QElapsedTimer>

class SyncEngine;

class ResyncScheduler : public QObject
{
    Q_OBJECT
public:
    explicit ResyncScheduler(SyncEngine *syncEngine, QObject *parent = nullptr);

public slots:
    void queue();

private:
    SyncEngine *m_syncEngine;
    QTimer *m_timer;
    QElapsedTimer m_pendingSince;
};

#endif
