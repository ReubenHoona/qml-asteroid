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

#ifndef WALLCLOCK_H
#define WALLCLOCK_H

#include <QDateTime>
#include <QObject>
#include <QTimer>

class QSocketNotifier;

// A ticking clock that emits timeChanged() on the next second, minute or
// day boundary of the local time, as stock's watch face engine updates on
// TIME_TICK and DATE_CHANGED and at once on TIME_SET and TIMEZONE_CHANGED
// (R23-D, c-controls U1b; tests/wallclock):
// - the boundaries are instants of the wall clock (a day the clocks go
//   forward has 23 hours), armed on a CLOCK_REALTIME timerfd, so a tick that
//   came due while the system slept comes at the resume (a timer of the
//   monotonic clock waits the time asleep over again);
// - when the system time is set the time comes at once and the tick is
//   armed again from the new time (TFD_TIMER_CANCEL_ON_SET; a resume also
//   cancels the timer: then it is armed again and only a tick that came due
//   is sent);
// - timed's settings_changed (time zone, manual time) does the same.
// Without a timerfd (not Linux) a QTimer waits for the boundary.
class WallClock : public QObject
{
    Q_OBJECT

    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(QDateTime time READ time NOTIFY timeChanged)
    Q_PROPERTY(UpdateFrequency updateFrequency READ updateFrequency WRITE setUpdateFrequency NOTIFY updateFrequencyChanged)

public:
    enum UpdateFrequency { Day, Minute, Second };
    Q_ENUM(UpdateFrequency)

    explicit WallClock(QObject *parent = nullptr);
    ~WallClock() override;

    bool enabled() const;
    void setEnabled(bool enabled);

    QDateTime time() const;

    UpdateFrequency updateFrequency() const;
    void setUpdateFrequency(UpdateFrequency frequency);

signals:
    void enabledChanged();
    void timeChanged();
    void updateFrequencyChanged();

private slots:
    // timed's settings_changed on the system bus: the zone or the time changed
    void timeSettingsChanged();

private:
    void scheduleTick();
    void timerFdReady();
    // the next boundary after now, in ms since the epoch
    static qint64 nextBoundary(const QDateTime &now, UpdateFrequency frequency);

    QTimer m_timer;
    UpdateFrequency m_updateFrequency;
    bool m_enabled;
    int m_fd = -1;
    QSocketNotifier *m_notifier = nullptr;
    qint64 m_deadline = 0;       // the armed boundary, ms since the epoch
    qint64 m_realMinusBoot = 0;  // when armed: tells a time set (it moves) from a resume (it does not)
};

#endif // WALLCLOCK_H
