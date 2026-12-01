// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R16 C-controls: DatePicker's date logic (Settings' Set date and setup; before only its texts were tested):
// the column order from the locale's short date format (mdy, dmy, ymd), month lengths with leap years (2000 and
// 2024 leap, 1900, 2023 and 2100 not), the first selection, setDate() inside stock's 1900..2100 range, an invalid
// day (31 January, then February) moves to the month's last day once nothing scrolls and the day column takes the
// month's length, Confirm gives month 1..12 and nothing while the day is invalid.
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Component {
        id: dpComp
        DatePicker { anchors.fill: parent }
    }
    SignalSpy { id: spy; signalName: "confirmed" }

    TestCase {
        id: tc
        name: "R16DatePicker"
        when: windowShown

        function make(loc, d) {
            var p = createTemporaryObject(dpComp, top, { locale: Qt.locale(loc), date: d })
            verify(p, "created")
            waitForRendering(p)
            tryVerify(function () { return !p.scrolling }, 5000)
            return p
        }

        function test_01_order_from_the_locale() {
            compare(make("en_US", new Date(2026, 2, 14)).order, "mdy")
            compare(make("en_GB", new Date(2026, 2, 14)).order, "dmy")
            compare(make("de_DE", new Date(2026, 2, 14)).order, "dmy")
            compare(make("ja_JP", new Date(2026, 2, 14)).order, "ymd")
            compare(make("ko_KR", new Date(2026, 2, 14)).order, "ymd")
        }

        function test_02_month_lengths() {
            var p = make("en_GB", new Date(2026, 2, 14))
            compare(p.daysInMonth(2024, 2), 29, "2024 is a leap year")
            compare(p.daysInMonth(2023, 2), 28)
            compare(p.daysInMonth(2000, 2), 29, "2000 is a leap year (400)")
            compare(p.daysInMonth(1900, 2), 28, "1900 is not (100)")
            compare(p.daysInMonth(2100, 2), 28, "2100 is not (100)")
            compare(p.daysInMonth(2026, 1), 31)
            compare(p.daysInMonth(2026, 4), 30)
            compare(p.daysInMonth(2026, 12), 31)
        }

        function test_03_first_selection() {
            var orders = [["en_US", "mdy"], ["en_GB", "dmy"], ["ja_JP", "ymd"]]
            for (var i = 0; i < orders.length; i++) {
                var p = make(orders[i][0], new Date(2026, 2, 14))
                tryCompare(p, "selectedYear", 2026, 3000, orders[i][0])
                tryCompare(p, "selectedMonth", 3, 3000, orders[i][0] + ": months 1..12")
                tryCompare(p, "selectedDay", 14, 3000, orders[i][0])
                verify(p.dayValid)
                verify(p.confirmEnabled)
                compare(p.pickerAt(p.order.indexOf("d")).count, 31, "March has 31 days")
                compare(p.pickerAt(p.order.indexOf("m")).count, 12)
                compare(p.pickerAt(p.order.indexOf("y")).count, 201, "1900..2100")
            }
        }

        function test_04_set_date_keeps_the_range() {
            var p = make("en_GB", new Date(2026, 2, 14))
            p.setDate(new Date(1850, 0, 1), false)
            tryCompare(p, "selectedYear", 1900, 3000, "before 1900: 1900")
            p.setDate(new Date(2200, 5, 1), false)
            tryCompare(p, "selectedYear", 2100, 3000, "after 2100: 2100")
            p.setDate(new Date(2000, 1, 29), false)
            tryCompare(p, "selectedYear", 2000)
            tryCompare(p, "selectedMonth", 2)
            tryCompare(p, "selectedDay", 29, 3000, "29 February 2000 exists")
            tryVerify(function () { return !p.scrolling }, 5000)
            wait(100)
            compare(p.selectedDay, 29, "and stays")
            verify(p.dayValid)
        }

        function test_05_invalid_day_moves_to_the_last_day() {
            var p = make("en_GB", new Date(2024, 0, 31))
            tryCompare(p, "selectedDay", 31)
            var dayCol = p.order.indexOf("d"), monthCol = p.order.indexOf("m"), yearCol = p.order.indexOf("y")
            p.setValue(monthCol, 1, false)        // February 2024: 29 days
            tryCompare(p, "selectedMonth", 2)
            compare(p.monthLength, 29)
            tryCompare(p, "selectedDay", 29, 5000, "31 February moves to the 29th")
            tryCompare(p.pickerAt(dayCol), "count", 29, 5000, "the day column takes the month's length")
            verify(p.dayValid)
            verify(p.confirmEnabled)
            p.setValue(yearCol, 2023 - p.minimumYear, false)   // February 2023: 28 days
            tryCompare(p, "selectedYear", 2023)
            tryCompare(p, "selectedDay", 28, 5000, "29 February 2023 moves to the 28th")
            tryCompare(p.pickerAt(dayCol), "count", 28, 5000)
            p.setValue(monthCol, 2, false)        // March: the column grows again, the day stays
            tryCompare(p, "selectedMonth", 3)
            tryCompare(p.pickerAt(dayCol), "count", 31, 5000, "March: 31 days again")
            wait(200)
            compare(p.selectedDay, 28, "the day stays where it was")
        }

        function test_06_confirm() {
            var p = make("en_US", new Date(2026, 2, 14))
            tryCompare(p, "selectedDay", 14)
            spy.clear()
            spy.target = p
            p.accepted()
            compare(spy.count, 1)
            compare(spy.signalArguments[0][0], 2026)
            compare(spy.signalArguments[0][1], 3, "month 1..12")
            compare(spy.signalArguments[0][2], 14)
            // the day invalid (31 April before the column settles): no confirmation
            var p2 = make("en_GB", new Date(2026, 0, 31))
            tryCompare(p2, "selectedDay", 31)
            spy.clear()
            spy.target = p2
            p2.setValue(p2.order.indexOf("m"), 3, false)    // April
            if (p2.selectedMonth === 4 && !p2.dayValid) {
                verify(!p2.confirmEnabled, "Confirm disabled while the day is invalid")
                p2.accepted()
                compare(spy.count, 0, "no date confirmed while the day is invalid")
            } else {
                console.log("R16DatePicker: the day settled at once; the invalid-day confirm is not reachable here")
            }
            tryCompare(p2, "selectedDay", 30, 5000)
            p2.accepted()
            compare(spy.count, 1)
            compare(spy.signalArguments[0][1], 4)
            compare(spy.signalArguments[0][2], 30)
        }
    }
}
