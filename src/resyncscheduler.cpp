#include "resyncscheduler.h"
#include "syncengine.h"

static const int RESYNC_DEBOUNCE_MS = 1500;
static const qint64 RESYNC_MAX_PENDING_MS = 10000;

ResyncScheduler::ResyncScheduler(SyncEngine *syncEngine, QObject *parent)
    : QObject(parent)
    , m_syncEngine(syncEngine)
    , m_timer(new QTimer(this))
{
    m_timer->setSingleShot(true);
    m_timer->setInterval(RESYNC_DEBOUNCE_MS);
    connect(m_timer, &QTimer::timeout, this, [this]() {
        m_pendingSince.invalidate();
        m_syncEngine->sync();
    });
}

void ResyncScheduler::queue()
{
    if (!m_pendingSince.isValid()) {
        m_pendingSince.start();
    } else if (m_pendingSince.elapsed() >= RESYNC_MAX_PENDING_MS) {
        m_timer->stop();
        m_pendingSince.invalidate();
        m_syncEngine->sync();
        return;
    }
    m_timer->start();
}
