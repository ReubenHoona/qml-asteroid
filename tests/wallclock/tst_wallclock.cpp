/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 *
 * R23-D (c-controls U1b): WallClock, the clock of every face, TimeText, Today and the Date & time page.
 * Stock's watch face engine (WallpaperService engine of the wearable support library) updates on every
 * TIME_TICK and at once on DATE_CHANGED, TIME_SET and TIMEZONE_CHANGED (sysui decomp defpackage/ot.java:50-57,
 * os.java:18-23); TIME_TICK and DATE_CHANGED come from wall-clock alarms (they count the time asleep).
 *
 * Local time is steered with POSIX TZ strings (no zone files, no change to the system clock): an offset with
 * seconds puts the next minute or midnight a few seconds away, a daylight saving rule puts a spring-forward
 * just before midnight. Nothing here sets the clock, needs a D-Bus bus or reads anything of the machine's.
 *
 * Build: tests/wallclock/CMakeLists.txt (host), or tests/run-qemu.sh wallclock (aarch64, qemu).
 */
#include <QtTest>
#include <QDateTime>
#include <QSignalSpy>

#include <ctime>

#include "wallclock.h"

class TestWallClock : public QObject
{
    Q_OBJECT

private:
    /* A POSIX TZ offset string for local = UTC + east seconds (POSIX counts west) */
    static QByteArray posixOffset(qint64 east)
    {
        const qint64 west = -east;
        const qint64 a = qAbs(west);
        return QByteArray(west < 0 ? "-" : "") + QByteArray::number(a / 3600) + ':'
                + QByteArray::number(a / 60 % 60).rightJustified(2, '0') + ':'
                + QByteArray::number(a % 60).rightJustified(2, '0');
    }
    /* east seconds in -12 h..12 h that put the local time of day at tod (seconds) now */
    static qint64 eastFor(int tod)
    {
        const QDateTime utc = QDateTime::currentDateTimeUtc();
        const int now = utc.time().msecsSinceStartOfDay() / 1000;
        qint64 east = ((tod - now) % 86400 + 86400) % 86400;
        if (east > 43200)
            east -= 86400;
        return east;
    }
    static void setTz(const QByteArray &tz)
    {
        qputenv("TZ", tz);
        tzset();
    }
    /* local time of day: tod seconds (plus what is left of this second) */
    static void localNear(int tod)
    {
        setTz("AAA" + posixOffset(eastFor(tod)));
        const int got = QTime::currentTime().msecsSinceStartOfDay() / 1000;
        QVERIFY2(qAbs(got - tod % 86400) <= 1, "the local time follows TZ");
    }

private slots:
    void initTestCase()
    {
        // no system bus: the clock's settings_changed subscription must not reach the machine's own
        qputenv("DBUS_SYSTEM_BUS_ADDRESS", "unix:path=/nonexistent/tst_wallclock");
    }
    void init()
    {
        setTz("UTC0");
    }
    void cleanupTestCase()
    {
        setTz("UTC0");
    }

    void test_1_defaults()
    {
        WallClock c;
        QVERIFY(c.enabled());
        QCOMPARE(c.updateFrequency(), WallClock::Second);
        QVERIFY(qAbs(c.time().msecsTo(QDateTime::currentDateTime())) < 1000);
    }

    void test_2_properties()
    {
        WallClock c;
        QSignalSpy en(&c, &WallClock::enabledChanged);
        QSignalSpy fr(&c, &WallClock::updateFrequencyChanged);
        c.setEnabled(false);
        QCOMPARE(en.count(), 1);
        QSignalSpy tick(&c, &WallClock::timeChanged);
        c.setEnabled(false);
        QCOMPARE(en.count(), 1);
        c.setEnabled(true);
        QCOMPARE(en.count(), 2);
        QCOMPARE(tick.count(), 1);   // the time at once when it comes on (a face shows the time it wakes to)
        c.setUpdateFrequency(WallClock::Minute);
        QCOMPARE(fr.count(), 1);
        c.setUpdateFrequency(WallClock::Minute);
        QCOMPARE(fr.count(), 1);
        QCOMPARE(c.updateFrequency(), WallClock::Minute);
    }

    void test_3_seconds_land_on_the_second()
    {
        WallClock c;
        QList<QTime> at;
        connect(&c, &WallClock::timeChanged, this, [&at]() { at << QTime::currentTime(); });
        QTRY_VERIFY_WITH_TIMEOUT(at.size() >= 3, 6000);
        for (int i = 0; i < at.size(); i++)
            QVERIFY2(at[i].msec() < 400, qPrintable(QStringLiteral("tick %1 at %2").arg(i).arg(at[i].toString("hh:mm:ss.zzz"))));
        for (int i = 1; i < at.size(); i++)
            QVERIFY(at[i].second() != at[i - 1].second());
    }

    void test_4_disabled_does_not_tick()
    {
        WallClock c;
        c.setEnabled(false);
        QSignalSpy tick(&c, &WallClock::timeChanged);
        QTest::qWait(2300);
        QCOMPARE(tick.count(), 0);
    }

    void test_5_minute_on_the_minute()
    {
        localNear(10 * 3600 + 20 * 60 + 56);
        WallClock c;
        c.setUpdateFrequency(WallClock::Minute);
        QList<QTime> at;
        connect(&c, &WallClock::timeChanged, this, [&at]() { at << QTime::currentTime(); });
        QTest::qWait(1500);
        QCOMPARE(at.size(), 0);      // not before the minute
        QTRY_VERIFY_WITH_TIMEOUT(at.size() >= 1, 6000);
        QCOMPARE(at[0].hour(), 10);
        QCOMPARE(at[0].minute(), 21);
        QCOMPARE(at[0].second(), 0);
        QVERIFY(at[0].msec() < 400);
        QTest::qWait(1500);
        QCOMPARE(at.size(), 1);      // one tick a minute
    }

    void test_6_frequency_change_rearms()
    {
        localNear(9 * 3600 + 10);
        WallClock c;
        QSignalSpy tick(&c, &WallClock::timeChanged);
        QTRY_VERIFY_WITH_TIMEOUT(tick.count() >= 1, 3000);
        c.setUpdateFrequency(WallClock::Minute);
        const int n = tick.count();
        QTest::qWait(2300);
        QCOMPARE(tick.count(), n);   // the second ticks stop: the next one is at 09:01:00
    }

    void test_7_day_at_midnight()
    {
        localNear(23 * 3600 + 59 * 60 + 56);
        const QDate today = QDate::currentDate();
        WallClock c;
        c.setUpdateFrequency(WallClock::Day);
        QList<QDateTime> at;
        connect(&c, &WallClock::timeChanged, this, [&at]() { at << QDateTime::currentDateTime(); });
        QTest::qWait(1500);
        QCOMPARE(at.size(), 0);
        QTRY_VERIFY_WITH_TIMEOUT(at.size() >= 1, 7000);
        QCOMPARE(at[0].date(), today.addDays(1));
        QCOMPARE(at[0].time().hour(), 0);
        QCOMPARE(at[0].time().minute(), 0);
        QCOMPARE(at[0].time().second(), 0);
    }

    /* The day the clocks go forward: the date still changes at midnight. Local standard time 22:59:48, the
     * clocks go forward at 22:59:53 (to 23:59:53), midnight comes 12 s from now, not 1 h 12 s (a day of 23 h
     * counted as 24). */
    void test_8_day_after_spring_forward()
    {
        const qint64 east = eastFor(22 * 3600 + 59 * 60 + 48);
        const QDate localDate = QDateTime::currentDateTimeUtc().addSecs(east).date();
        const int startDay = localDate.dayOfYear() - 1;          // POSIX n: 0..365, 29 February counted
        const int endDay = (startDay + 150) % 365;
        setTz("AAA" + posixOffset(east) + "BBB," + QByteArray::number(startDay) + "/22:59:53,"
              + QByteArray::number(endDay) + "/2");
        QCOMPARE(QTime::currentTime().hour(), 22);
        WallClock c;
        c.setUpdateFrequency(WallClock::Day);
        QList<QDateTime> at;
        connect(&c, &WallClock::timeChanged, this, [&at]() { at << QDateTime::currentDateTime(); });
        QTRY_VERIFY_WITH_TIMEOUT(QTime::currentTime().hour() == 23, 9000);   // the clocks went forward
        QTRY_VERIFY_WITH_TIMEOUT(at.size() >= 1, 12000);
        QCOMPARE(at[0].date(), localDate.addDays(1));
        QCOMPARE(at[0].time().hour(), 0);
        QCOMPARE(at[0].time().minute(), 0);
    }

    /* The system time or the time zone changes (stock TIME_SET, TIMEZONE_CHANGED; here timed's settings_changed,
     * which the clock follows on the system bus): the time at once, and the next tick from the new time. */
    void test_9_time_settings_changed()
    {
        localNear(10 * 3600);
        WallClock c;
        c.setUpdateFrequency(WallClock::Day);
        QList<QDateTime> at;
        connect(&c, &WallClock::timeChanged, this, [&at]() { at << QDateTime::currentDateTime(); });
        localNear(23 * 3600 + 59 * 60 + 56);   // another zone: midnight is 4 s away now
        const QDate today = QDate::currentDate();
        QVERIFY2(QMetaObject::invokeMethod(&c, "timeSettingsChanged"), "a slot for timed's settings_changed");
        QCOMPARE(at.size(), 1);                // the time at once
        QTRY_VERIFY_WITH_TIMEOUT(at.size() >= 2, 7000);
        QCOMPARE(at[1].date(), today.addDays(1));
        QCOMPARE(at[1].time().hour(), 0);
    }
};

QTEST_GUILESS_MAIN(TestWallClock)
#include "tst_wallclock.moc"
