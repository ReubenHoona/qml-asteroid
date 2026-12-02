/*
 * Copyright (C) 2012 Jolla Ltd.
 * Contact: Martin Jones <martin.jones@jollamobile.com>
 * Copyright (C) 2026 - Florent Revest <revestflo@gmail.com>
 *
 * You may use this file under the terms of the BSD license as follows:
 *
 * "Redistribution and use in source and binary forms, with or without
 * modification, are permitted provided that the following conditions are
 * met:
 *   * Redistributions of source code must retain the above copyright
 *     notice, this list of conditions and the following disclaimer.
 *   * Redistributions in binary form must reproduce the above copyright
 *     notice, this list of conditions and the following disclaimer in
 *     the documentation and/or other materials provided with the
 *     distribution.
 *   * Neither the name of Jolla Ltd. nor the names of its contributors
 *     may be used to endorse or promote products derived from this
 *     software without specific prior written permission.
 *
 * THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
 * "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
 * LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
 * A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT
 * OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,
 * SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT
 * LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE,
 * DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY
 * THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
 * (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
 * OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE."
 */

#include "wallclock.h"

#include <QDBusConnection>
#include <QSocketNotifier>
#include <QTime>

#include <climits>

#ifdef Q_OS_LINUX
#include <errno.h>
#include <stdint.h>
#include <sys/timerfd.h>
#include <time.h>
#include <unistd.h>
#endif

#ifdef Q_OS_LINUX
// CLOCK_REALTIME - CLOCK_BOOTTIME in ms: constant across a suspend (both count it), moved by a time set
static qint64 realMinusBoot()
{
    struct timespec r, b;
    clock_gettime(CLOCK_REALTIME, &r);
    clock_gettime(CLOCK_BOOTTIME, &b);
    return (qint64(r.tv_sec) - qint64(b.tv_sec)) * 1000 + (r.tv_nsec - b.tv_nsec) / 1000000;
}
#endif

WallClock::WallClock(QObject *parent)
    : QObject(parent), m_updateFrequency(Second), m_enabled(true)
{
    m_timer.setSingleShot(true);
    m_timer.setTimerType(Qt::PreciseTimer);
    connect(&m_timer, &QTimer::timeout, this, [this]() {
        emit timeChanged();
        scheduleTick();
    });
#ifdef Q_OS_LINUX
    m_fd = timerfd_create(CLOCK_REALTIME, TFD_NONBLOCK | TFD_CLOEXEC);
    if (m_fd >= 0) {
        m_notifier = new QSocketNotifier(m_fd, QSocketNotifier::Read, this);
        connect(m_notifier, &QSocketNotifier::activated, this, &WallClock::timerFdReady);
    }
#endif
    // timed (com.nokia.time) sends settings_changed when the time zone or the time is set
    QDBusConnection::systemBus().connect(QStringLiteral("com.nokia.time"), QStringLiteral("/com/nokia/time"),
                                         QStringLiteral("com.nokia.time"), QStringLiteral("settings_changed"),
                                         this, SLOT(timeSettingsChanged()));
    scheduleTick();
}

WallClock::~WallClock()
{
#ifdef Q_OS_LINUX
    if (m_fd >= 0) {
        delete m_notifier;
        m_notifier = nullptr;
        ::close(m_fd);
    }
#endif
}

bool WallClock::enabled() const
{
    return m_enabled;
}

void WallClock::setEnabled(bool enabled)
{
    if (m_enabled == enabled)
        return;

    m_enabled = enabled;
    scheduleTick();
    emit enabledChanged();
    if (m_enabled)
        emit timeChanged();
}

QDateTime WallClock::time() const
{
    return QDateTime::currentDateTime();
}

WallClock::UpdateFrequency WallClock::updateFrequency() const
{
    return m_updateFrequency;
}

void WallClock::setUpdateFrequency(UpdateFrequency frequency)
{
    if (m_updateFrequency == frequency)
        return;

    m_updateFrequency = frequency;
    scheduleTick();
    emit updateFrequencyChanged();
}

qint64 WallClock::nextBoundary(const QDateTime &now, UpdateFrequency frequency)
{
    const qint64 ms = now.toMSecsSinceEpoch();
    const QTime t = now.time();
    qint64 next = 0;
    switch (frequency) {
    case Day:
        // the next local midnight as an instant: 23 or 25 hours away on the days the clocks change
        next = QDateTime(now.date().addDays(1), QTime(0, 0)).toMSecsSinceEpoch();
        break;
    case Minute:
        // the local minute (a zone's offset may have seconds)
        next = ms - (t.second() * 1000 + t.msec()) + 60000;
        break;
    case Second:
        next = ms - t.msec() + 1000;
        break;
    }
    return next > ms ? next : ms + 1;
}

void WallClock::scheduleTick()
{
    m_timer.stop();
#ifdef Q_OS_LINUX
    if (m_fd >= 0) {
        struct itimerspec off = {};
        timerfd_settime(m_fd, 0, &off, nullptr);
    }
#endif
    if (!m_enabled)
        return;

    const QDateTime now = QDateTime::currentDateTime();
    m_deadline = nextBoundary(now, m_updateFrequency);
#ifdef Q_OS_LINUX
    if (m_fd >= 0) {
        struct itimerspec at = {};
        at.it_value.tv_sec = time_t(m_deadline / 1000);
        at.it_value.tv_nsec = long(m_deadline % 1000) * 1000000L;
        m_realMinusBoot = realMinusBoot();
        if (timerfd_settime(m_fd, TFD_TIMER_ABSTIME | TFD_TIMER_CANCEL_ON_SET, &at, nullptr) == 0)
            return;
    }
#endif
    // no timerfd: wait for the boundary on the monotonic clock
    const qint64 wait = m_deadline - now.toMSecsSinceEpoch();
    m_timer.start(int(wait < 1 ? 1 : wait > INT_MAX ? INT_MAX : wait));
}

void WallClock::timerFdReady()
{
#ifdef Q_OS_LINUX
    uint64_t expirations = 0;
    const ssize_t r = ::read(m_fd, &expirations, sizeof expirations);
    if (r < 0 && errno == EAGAIN)
        return;
    if (!m_enabled)
        return;
    if (r < 0 && errno == ECANCELED) {
        // the wall clock moved against the monotonic one: a time set, or a resume from suspend. Armed again
        // from now; the time at once when it was set, or when the boundary passed while asleep.
        const bool set = qAbs(realMinusBoot() - m_realMinusBoot) > 500;
        const bool due = QDateTime::currentMSecsSinceEpoch() >= m_deadline;
        scheduleTick();
        if (set || due)
            emit timeChanged();
        return;
    }
    emit timeChanged();
    scheduleTick();
#endif
}

void WallClock::timeSettingsChanged()
{
    if (!m_enabled)
        return;
    scheduleTick();
    emit timeChanged();
}
