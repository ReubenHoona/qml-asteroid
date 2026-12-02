// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R23-D item 5, the small ones:
// - c-controls U2: TimePicker type "auto" takes the 12/24 hour format once, when it is made, as stock (DateFormat.
//   is24HourFormat in TimePicker's defaults, TimePickerKt.java:445; a change of the setting composes nothing again):
//   a flip while it is open keeps its columns and the time scrolled to (before: the columns were rebuilt at the first
//   time given). A column fewer leaves no value behind in PickerGroup.values.
// - c-settings O1: RemorseTimer is opaque black once shown, as stock's full-screen windows (Dialog: opaque #000000,
//   the screen under it only while it fades); at 80 % the page's text showed through the countdown.
// - p-l10n WO-12: the Material Symbols arrows, send, undo/redo, log in/out and backspace mirror in a right-to-left
//   layout as the Ionicons ones do (stock's autoMirrored drawables: Settings' PIN backspace ic_backspace_new.xml);
//   media transport and volume do not.
// TimeFormat's flag is put back; no dconf is written.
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
    Component {
        id: pageComp
        Item {
            anchors.fill: parent
            property alias remorse: r
            // the page under the countdown: white, so anything showing through is seen
            Rectangle { anchors.fill: parent; color: "#ffffff" }
            RemorseTimer { id: r; duration: 3000; action: "Installing"; cancelText: "Tap to cancel" }
        }
    }
    Component {
        id: iconsComp
        Item {
            property bool rtl: false
            LayoutMirroring.enabled: rtl
            LayoutMirroring.childrenInherit: true
            property var icons: [back, arrowBack, arrowFwd, send, undo, login, logout, play, volume, skip, ionBack]
            Icon { id: back; name: "ms-backspace"; width: 48; height: 48 }
            Icon { id: arrowBack; name: "ms-arrow_back"; width: 48; height: 48 }
            Icon { id: arrowFwd; name: "ms-arrow_forward"; width: 48; height: 48 }
            Icon { id: send; name: "ms-send-fill"; width: 48; height: 48 }
            Icon { id: undo; name: "ms-undo-fill"; width: 48; height: 48 }
            Icon { id: login; name: "ms-login"; width: 48; height: 48 }
            Icon { id: logout; name: "ms-logout"; width: 48; height: 48 }
            Icon { id: play; name: "ms-play_arrow-fill"; width: 48; height: 48 }
            Icon { id: volume; name: "ms-volume_up"; width: 48; height: 48 }
            Icon { id: skip; name: "ms-skip_next"; width: 48; height: 48 }
            Icon { id: ionBack; name: "ios-backspace"; width: 48; height: 48 }
        }
    }

    TestCase {
        id: tc
        name: "R23Small"
        when: windowShown

        property var saved12

        function initTestCase() { saved12 = TimeFormat._use12hValue }
        function cleanup() { TimeFormat._use12hValue = saved12 }

        function make(props) {
            var p = createTemporaryObject(tpComp, top, props)
            verify(p, "created")
            waitForRendering(p)
            tryVerify(function () { return !p.scrolling }, 5000)
            return p
        }

        function test_01_auto_keeps_the_format_it_opened_with() {
            TimeFormat._use12hValue = false
            var p = make({ hour: 9, minute: 15 })
            compare(p.twelveHour, false, "24 hour system: 24 hours")
            compare(p.columnCount, 2)
            p.setTime(14, 35, 0, false)
            tryCompare(p, "selectedHour", 14)
            compare(p.selectedMinute, 35)
            TimeFormat._use12hValue = true      // the setting changes (Settings, the phone) while the picker is open
            wait(200)
            compare(p.twelveHour, false, "the open picker keeps its format")
            compare(p.columnCount, 2, "and its columns")
            compare(p.selectedHour, 14, "and the time scrolled to")
            compare(p.selectedMinute, 35)
            compare(p.values.length, 2)
            var q = make({ hour: 14, minute: 35 })
            compare(q.twelveHour, true, "a picker made now: 12 hours")
            compare(q.columnCount, 3)
            tryCompare(q, "selectedHour", 14)
        }

        function test_02_forced_types_still_follow_type() {
            TimeFormat._use12hValue = true
            var p = make({ type: "24h", hour: 7, minute: 5 })
            compare(p.twelveHour, false, "\"24h\" forces 24 hours")
            var q = make({ type: "12h", hour: 7, minute: 5 })
            TimeFormat._use12hValue = false
            compare(q.twelveHour, true, "\"12h\" forces 12 hours")
        }

        function test_03_a_column_fewer_leaves_no_value() {
            var p = make({ type: "hms", hour: 1, minute: 2, second: 3 })
            compare(p.columnCount, 3)
            tryCompare(p, "selectedSecond", 3)
            p.type = "24h"
            tryCompare(p, "columnCount", 2)
            tryVerify(function () { return !p.scrolling }, 5000)
            compare(p.values.length, 2, "two columns, two values")
            compare(p.selectedSecond, 0, "no seconds")
        }

        function test_04_remorse_is_opaque() {
            var h = createTemporaryObject(pageComp, top)
            waitForRendering(h)
            var r = h.remorse
            r.start()
            tryCompare(r, "opacity", 1, 2000)
            compare(Qt.color(r.color).a, 1, "opaque black")
            var img = grabImage(h)
            var c = img.pixel(12, 192)
            verify(c.r < 0.02 && c.g < 0.02 && c.b < 0.02,
                   "the white page does not show through beside the countdown: " + c)
            mouseClick(h, 192, 192)      // cancel
            tryCompare(r, "visible", false, 2000)
        }

        function test_05_material_symbols_mirror() {
            var set = createTemporaryObject(iconsComp, top, { rtl: false })
            for (var i = 0; i < set.icons.length; i++)
                compare(set.icons[i].mirrored, false, set.icons[i].name + " left to right")
            // an icon looks at its layout direction when it is placed (Icon::itemChange)
            set = createTemporaryObject(iconsComp, top, { rtl: true })
            var want = { "ms-backspace": true, "ms-arrow_back": true, "ms-arrow_forward": true, "ms-send-fill": true,
                         "ms-undo-fill": true, "ms-login": true, "ms-logout": true, "ms-play_arrow-fill": false,
                         "ms-volume_up": false, "ms-skip_next": false, "ios-backspace": true }
            for (i = 0; i < set.icons.length; i++) {
                var ic = set.icons[i]
                tryCompare(ic, "mirrored", want[ic.name], 1000, ic.name + " right to left")
            }
        }
    }
}
