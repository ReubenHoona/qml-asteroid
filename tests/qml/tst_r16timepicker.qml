// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R16 C-controls: TimePicker's values (the alarm, timer and Set time screens; before only its look and spoken texts
// were tested): in 12 hour time every hour of the day goes in and comes out as itself (option 11 is "12": 12 AM is
// 0, 12 PM is 12), the hour column shows 01..12 and the period column the locale's AM/PM, Confirm gives 0..23;
// "24h" and "hms" give the hour as it is and the seconds; setting hour/minute later moves the columns; a
// marker-first locale (ko_KR) puts the period column first and keeps the values. TimeFormat.locale is put back.
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Component {
        id: tpComp
        TimePicker { anchors.fill: parent }
    }
    SignalSpy { id: spy; signalName: "confirmed" }

    TestCase {
        id: tc
        name: "R16TimePicker"
        when: windowShown

        property var savedLocale

        function initTestCase() { savedLocale = TimeFormat.locale }
        function cleanup() { TimeFormat.locale = savedLocale }

        function make(props) {
            var p = createTemporaryObject(tpComp, top, props)
            verify(p, "created")
            waitForRendering(p)
            tryVerify(function () { return !p.scrolling }, 5000)
            return p
        }
        function shown(p, key) {
            var i = p._keys.indexOf(key)
            return p.columns[i].text(p.values[i])
        }

        function test_01_every_hour_in_12h() {
            var p = make({ type: "12h", hour: 9, minute: 15 })
            compare(p.twelveHour, true)
            compare(p.columnCount, 3)
            tryCompare(p, "selectedHour", 9)
            compare(p.selectedMinute, 15)
            for (var h = 0; h < 24; h++) {
                p.setTime(h, 7, 0, false)
                tryCompare(p, "selectedHour", h, 3000, "hour " + h + " comes back as itself")
                compare(p.selectedMinute, 7)
                var want = (h % 12 === 0) ? 12 : h % 12
                compare(shown(p, "hour"), (want < 10 ? "0" : "") + want, "the hour column at " + h)
                compare(shown(p, "period"), p._periodTexts[h < 12 ? 0 : 1], "the period at " + h)
            }
        }

        function test_02_confirm_gives_0_to_23() {
            var cases = [[0, 30], [12, 0], [23, 59], [6, 5]]
            for (var i = 0; i < cases.length; i++) {
                var p = make({ type: "12h", hour: cases[i][0], minute: cases[i][1] })
                tryCompare(p, "selectedHour", cases[i][0], 3000)
                spy.clear()
                spy.target = p
                p.accepted()
                compare(spy.count, 1)
                compare(spy.signalArguments[0][0], cases[i][0], "hour of " + cases[i])
                compare(spy.signalArguments[0][1], cases[i][1], "minute of " + cases[i])
                compare(spy.signalArguments[0][2], 0, "no seconds")
            }
        }

        function test_03_24h_and_hms() {
            var p = make({ type: "24h", hour: 0, minute: 0 })
            compare(p.twelveHour, false)
            compare(p.columnCount, 2)
            p.setTime(23, 58, 0, false)
            tryCompare(p, "selectedHour", 23)
            compare(p.selectedMinute, 58)
            compare(shown(p, "hour"), "23")
            p.setTime(-1, 0, 0, false)
            tryCompare(p, "selectedHour", 23, 3000, "-1 wraps to 23")
            p.setTime(24, 0, 0, false)
            tryCompare(p, "selectedHour", 0, 3000, "24 wraps to 0")
            var s = make({ type: "hms", hour: 1, minute: 2, second: 3 })
            compare(s.columnCount, 3)
            tryCompare(s, "selectedSecond", 3)
            s.setTime(13, 59, 58, false)
            tryCompare(s, "selectedHour", 13)
            tryCompare(s, "selectedSecond", 58)
            spy.clear()
            spy.target = s
            s.accepted()
            compare(spy.signalArguments[0][0], 13)
            compare(spy.signalArguments[0][1], 59)
            compare(spy.signalArguments[0][2], 58)
        }

        function test_04_properties_move_the_columns() {
            var p = make({ type: "12h", hour: 7, minute: 30 })
            tryCompare(p, "selectedHour", 7)
            p.hour = 19
            tryCompare(p, "selectedHour", 19, 3000, "hour set later")
            compare(shown(p, "period"), p._periodTexts[1])
            p.minute = 45
            tryCompare(p, "selectedMinute", 45, 3000, "minute set later")
            compare(p.selectedHour, 19, "the hour stays")
        }

        function test_05_period_first_locale() {
            TimeFormat.locale = Qt.locale("ko_KR")
            var p = make({ type: "12h", hour: 15, minute: 20 })
            compare(p.periodFirst, true, "ko_KR: the period first")
            compare(p._keys[0], "period")
            tryCompare(p, "selectedHour", 15)
            compare(p.selectedMinute, 20)
            p.setTime(0, 5, 0, false)
            tryCompare(p, "selectedHour", 0)
            compare(shown(p, "hour"), "12")
            p.setTime(12, 5, 0, false)
            tryCompare(p, "selectedHour", 12)
            spy.clear()
            spy.target = p
            p.accepted()
            compare(spy.signalArguments[0][0], 12)
            compare(spy.signalArguments[0][1], 5)
        }
    }
}
