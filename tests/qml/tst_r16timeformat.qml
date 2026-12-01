// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R16 C-controls: TimeFormat, the one 12/24 hour formatter every surface uses (some 80 call sites in the apps,
// no test of its own before). The flag is the raw key value (_use12hValue: true or "true" is 12 hour, anything else
// 24 hour); pattern A clock() has no marker and no leading zero in 12 hour time (midnight and noon are 12);
// pattern B time() has the locale's marker in 12 hour time only; marker(), timeParts() (with the locale's marker
// position, markerFirst), pattern C hour(), pattern D range() (the marker once for a shared period) and date().
// No dconf is written: the tests replace _use12hValue and locale and put them back.
// DateFormat (org.asteroid.utils) is the harness rootfs's, not this checkout's.
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R16TimeFormat"

    property var saved12
    property var savedLocale

    function initTestCase() {
        saved12 = TimeFormat._use12hValue
        savedLocale = TimeFormat.locale
    }
    function cleanup() {
        TimeFormat._use12hValue = saved12
        TimeFormat.locale = savedLocale
    }
    function at(h, m) { return new Date(2026, 5, 15, h, m, 0) }
    // ICU writes U+202F / U+00A0 before the marker in some locales
    function norm(s) { return String(s).replace(/[\s  ]+/g, " ").trim() }
    function use(loc, twelve) {
        TimeFormat.locale = Qt.locale(loc)
        TimeFormat._use12hValue = twelve
    }
    function count(hay, needle) {
        var n = 0, i = 0
        while (needle.length > 0 && (i = hay.indexOf(needle, i)) >= 0) { n++; i += needle.length }
        return n
    }

    function test_01_flag() {
        TimeFormat._use12hValue = false
        verify(TimeFormat.use24h, "false: 24 hour")
        TimeFormat._use12hValue = true
        verify(!TimeFormat.use24h, "true: 12 hour")
        TimeFormat._use12hValue = "true"
        verify(!TimeFormat.use24h, "the string \"true\" (a dconf string value): 12 hour")
        TimeFormat._use12hValue = undefined
        verify(TimeFormat.use24h, "no value: 24 hour")
    }

    function test_02_clock_12h_has_no_marker_and_no_leading_zero() {
        use("en_US", true)
        compare(norm(TimeFormat.clock(at(13, 5))), "1:05")
        compare(norm(TimeFormat.clock(at(0, 5))), "12:05", "midnight is 12")
        compare(norm(TimeFormat.clock(at(12, 0))), "12:00", "noon is 12")
        compare(norm(TimeFormat.clock(at(9, 30))), "9:30")
        compare(norm(TimeFormat.clock(at(23, 59))), "11:59")
        var loc = Qt.locale("en_US")
        for (var h = 0; h < 24; h++) {
            var s = norm(TimeFormat.clock(at(h, 7)))
            verify(/^(1[0-2]|[1-9]):07$/.test(s), "hour " + h + ": " + s)
            verify(s.indexOf(loc.amText) < 0 && s.indexOf(loc.pmText) < 0, "no marker at " + h + ": " + s)
        }
    }

    function test_03_clock_24h() {
        use("en_GB", false)
        compare(norm(TimeFormat.clock(at(13, 5))), "13:05")
        compare(norm(TimeFormat.clock(at(0, 5))), "00:05")
        use("de_DE", false)
        compare(norm(TimeFormat.clock(at(7, 45))), "07:45")
        use("en_US", false)
        compare(norm(TimeFormat.clock(at(23, 59))), "23:59", "24 hour wins over the locale's 12 hour habit")
    }

    function test_04_time_has_the_marker_in_12h_only() {
        use("en_US", true)
        var loc = Qt.locale("en_US")
        compare(norm(TimeFormat.time(at(13, 5))), "1:05 " + loc.pmText)
        compare(norm(TimeFormat.time(at(0, 5))), "12:05 " + loc.amText, "midnight: 12 AM")
        compare(norm(TimeFormat.time(at(12, 30))), "12:30 " + loc.pmText, "noon: 12 PM")
        for (var h = 0; h < 24; h++) {
            var s = norm(TimeFormat.time(at(h, 7)))
            verify(s.charAt(0) !== "0", "no leading zero at " + h + ": " + s)
            verify(s.indexOf(h < 12 ? loc.amText : loc.pmText) >= 0, "the marker at " + h + ": " + s)
        }
        use("en_US", false)
        compare(norm(TimeFormat.time(at(13, 5))), "13:05")
        compare(norm(TimeFormat.time(at(0, 5))), "00:05")
        use("en_GB", true)
        var gb = Qt.locale("en_GB")
        var t = norm(TimeFormat.time(at(18, 20)))
        verify(t.indexOf("6:20") === 0, "en_GB 12 hour: " + t)
        verify(t.indexOf(gb.pmText) > 0, "the locale's own marker text (" + gb.pmText + "): " + t)
    }

    function test_05_marker_and_parts() {
        use("en_US", true)
        var loc = Qt.locale("en_US")
        compare(TimeFormat.marker(at(0, 0)), loc.amText)
        compare(TimeFormat.marker(at(11, 59)), loc.amText)
        compare(TimeFormat.marker(at(12, 0)), loc.pmText)
        compare(TimeFormat.marker(at(23, 59)), loc.pmText)
        var p = TimeFormat.timeParts(at(7, 30))
        compare(norm(p.time), "7:30")
        compare(p.marker, loc.amText)
        compare(p.markerFirst, false)
        TimeFormat._use12hValue = false
        compare(TimeFormat.marker(at(15, 0)), "", "no marker in 24 hour time")
        p = TimeFormat.timeParts(at(15, 0))
        compare(norm(p.time), "15:00")
        compare(p.marker, "")
        compare(p.markerFirst, false)
        // a marker-first locale (Korean "a h:mm")
        use("ko_KR", true)
        verify(TimeFormat.markerFirst, "ko_KR writes the marker first")
        compare(TimeFormat.timeParts(at(15, 0)).markerFirst, true)
        var k = norm(TimeFormat.time(at(15, 0)))
        var ko = Qt.locale("ko_KR")
        verify(k.indexOf(ko.pmText) >= 0 && k.indexOf(ko.pmText) < k.indexOf("3:00"), "the marker before the time: " + k)
        TimeFormat._use12hValue = false
        compare(TimeFormat.timeParts(at(15, 0)).markerFirst, false, "never first in 24 hour time")
        use("en_US", true)
        verify(!TimeFormat.markerFirst, "en_US writes it after")
    }

    function test_06_hour_labels() {
        use("en_US", true)
        var loc = Qt.locale("en_US")
        compare(norm(TimeFormat.hour(at(6, 0))), "6 " + loc.amText)
        compare(norm(TimeFormat.hour(at(18, 0))), "6 " + loc.pmText)
        compare(norm(TimeFormat.hour(at(0, 0))), "12 " + loc.amText)
        use("en_US", false)
        var s = norm(TimeFormat.hour(at(6, 0)))
        verify(s === "06" || s === "6", "24 hour hour label: " + s)
        verify(s.indexOf(loc.amText) < 0)
        compare(norm(TimeFormat.hour(at(18, 0))), "18")
    }

    function test_07_range() {
        use("en_US", true)
        var loc = Qt.locale("en_US")
        var r = norm(TimeFormat.range(at(14, 30), at(15, 30)))
        verify(r.indexOf("2:30") >= 0 && r.indexOf("3:30") >= 0, "both ends: " + r)
        compare(count(r, loc.pmText), 1, "one shared marker: " + r)
        compare(count(r, loc.amText), 0, r)
        r = norm(TimeFormat.range(at(11, 0), at(13, 0)))
        compare(count(r, loc.amText), 1, "a marker each side: " + r)
        compare(count(r, loc.pmText), 1, "a marker each side: " + r)
        use("en_US", false)
        r = norm(TimeFormat.range(at(14, 30), at(15, 30)))
        verify(r.indexOf("14:30") >= 0 && r.indexOf("15:30") >= 0, "24 hour range: " + r)
        compare(count(r, loc.pmText), 0, r)
    }

    function test_08_date_skeletons() {
        use("en_US", true)
        var s = norm(TimeFormat.date(at(10, 0), "yMMMd"))
        verify(s.indexOf("Jun") >= 0 && s.indexOf("15") >= 0 && s.indexOf("2026") >= 0, "en_US yMMMd: " + s)
        verify(s.indexOf("Jun") < s.indexOf("15"), "month before day in en_US: " + s)
        use("en_GB", true)
        s = norm(TimeFormat.date(at(10, 0), "yMMMd"))
        verify(s.indexOf("15") < s.indexOf("Jun"), "day before month in en_GB: " + s)
        // no date argument: now
        verify(TimeFormat.clock().length > 0)
        verify(TimeFormat.clock(null).length > 0)
    }
}
