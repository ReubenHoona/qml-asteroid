// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R15: the Material 3 time and date pickers' starting state with the screen reader on. Stock
// (androidx.wear.compose.material3 TimePicker / DatePicker in the Settings decompile: TimePickerKt.java:513-530,
// $$ExternalSyntheticLambda0 / 1 / 6, DatePickerKt$DatePicker$1$1, DatePickerKt$$ExternalSyntheticLambda0 / 1 / 4):
// with touch exploration (TalkBack) on, no column is selected (TimePickerSelection None, selectedIndex null); every
// column says only its label ("Hour"); the heading is "Scroll to set time" / "Scroll to set date" (a heading, two
// lines from the top); a double tap on a column selects it, and then the columns say their values ("7 Hours"); the
// AM/PM column says the locale's AM or PM alone; DatePicker's Next does nothing until a column is selected. Without
// the reader nothing changes (the first column selected). A number picker (no stock counterpart) never starts
// unselected. The run's locale is C: the English built in.
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Component {
        id: timeComp
        Item {
            id: tr
            width: 384; height: 384
            property alias agent: agent
            property alias picker: tp
            property string type: "hms"
            property bool reader: true
            TimePicker { id: tp; anchors.fill: parent; type: tr.type; hour: 7; minute: 1; second: 30; touchExploration: tr.reader }
            ScreenReaderAgent { id: agent; root: tr }
        }
    }
    Component {
        id: dateComp
        Item {
            id: dr
            width: 384; height: 384
            property alias agent: agent
            property alias picker: dp
            DatePicker { id: dp; anchors.fill: parent; date: new Date(2026, 11, 1); touchExploration: true }
            ScreenReaderAgent { id: agent; root: dr }
        }
    }
    Component {
        id: numberComp
        Item {
            id: nr
            width: 384; height: 384
            property alias picker: np
            NumberPicker { id: np; anchors.fill: parent; title: "Steps"; count: 10; touchExploration: true }
        }
    }

    TestCase {
        id: tc
        name: "R15Picker"
        when: windowShown

        function make(comp, props) {
            var s = createTemporaryObject(comp, top, props || {})
            verify(s !== null, "the picker is made")
            waitForRendering(s)
            return s
        }
        function nodeNamed(agent, name) {
            var ns = agent.nodes()
            for (var i = 0; i < ns.length; i++)
                if (ns[i].name === name)
                    return ns[i]
            return null
        }

        // the reader on: no column selected, each says its label, the heading says to scroll
        function test_01_starts_unselected() {
            compare(qsTrId("id-ctl-time-picker-heading"), "Scroll to set time")
            var s = make(timeComp)
            var p = s.picker
            compare(p.focusIndex, -1, "no column selected")
            compare(p.noneSelected, true)
            compare(p.heading, "Scroll to set time")
            compare(p.rotaryTarget, null, "the crown turns no column")
            for (var i = 0; i < 3; i++) {
                var n = s.agent.focusOn(p.pickerAt(i))
                compare(n.name, ["Hour", "Minute", "Second"][i], "only the label")
                compare(n.description, "")
                compare(n.inputFocused, false, "no column being set")
                compare(n.clickLabel, "Adjust the value")
                compare(p.pickerAt(i).focused, false, "drawn as an unselected column")
            }
            // the heading fades in (stock FadeLabel), then it is read
            tryVerify(function () { return nodeNamed(s.agent, "Scroll to set time") !== null }, 3000, "the heading is read")
            compare(nodeNamed(s.agent, "Scroll to set time").role, "heading")
        }

        // the heading's place: from the top, a 38 dp band, two lines; once a column is selected, the 14 dp spacer
        function test_02_heading_place() {
            var s = make(timeComp)
            var l = s.picker.headingItem
            compare(l.y, 0)
            compare(l.height, Theme.dp(38))
            compare(l.maximumLineCount, 2)
            s.picker.focusIndex = 0
            compare(l.y, Theme.dp(14))
            compare(l.height, Theme.dp(24))
            tryCompare(s.picker, "heading", "Hour")
        }

        // a double tap on a column selects it: it is the one being set, the columns say their values
        function test_03_double_tap_selects() {
            var s = make(timeComp)
            var p = s.picker
            s.agent.focusOn(p.pickerAt(1))
            verify(s.agent.activate())
            tryCompare(p, "focusIndex", 1, 3000)
            var n = s.agent.current()
            compare(n.name, "1 Minute")
            compare(n.inputFocused, true)
            compare(n.clickLabel, "Select the value")
            compare(s.agent.focusOn(p.pickerAt(0)).name, "7 Hours")
            compare(p.heading, "Minute")
            verify(p.rotaryTarget !== null)
        }

        // the 12 hour picker's AM/PM column: its label while none is selected, then the locale's AM or PM alone
        function test_04_period_column() {
            var s = make(timeComp, { type: "12h" })
            var p = s.picker
            var per = null
            for (var i = 0; i < 3; i++)
                if (p.pickerAt(i).count === 2)
                    per = p.pickerAt(i)
            verify(per !== null)
            var n = s.agent.focusOn(per)
            compare(n.name, "Period")
            compare(n.description, "")
            p.focusIndex = 0
            n = s.agent.focusOn(per)
            compare(n.name, Qt.locale().amText !== "" ? Qt.locale().amText : "AM", "7 in the morning: AM, no label")
            compare(n.description, "")
        }

        // without the reader: the first column selected, as before; the reader going on starts unselected again
        function test_05_reader_off_and_toggled() {
            var s = make(timeComp, { reader: false })
            var p = s.picker
            compare(p.focusIndex, 0)
            compare(p.heading, "Hour")
            compare(s.agent.focusOn(p.pickerAt(0)).name, "7 Hours")
            s.reader = true
            compare(p.focusIndex, -1, "stock remembers the selection per touch exploration state")
            s.reader = false
            compare(p.focusIndex, 0)
        }

        // the date picker: its heading, labels only, Next does nothing until a column is selected
        function test_06_date_picker() {
            compare(qsTrId("id-ctl-date-picker-heading"), "Scroll to set date")
            var s = make(dateComp)
            var p = s.picker
            compare(p.focusIndex, -1)
            compare(p.heading, "Scroll to set date")
            var labels = []
            for (var i = 0; i < 3; i++) {
                var n = s.agent.focusOn(p.pickerAt(i))
                labels.push(n.name)
                compare(n.description, "")
            }
            labels.sort()
            compare(JSON.stringify(labels), JSON.stringify(["Day", "Month", "Year"]))
            compare(p.showsNext, true)
            mouseClick(p.button)
            compare(p.focusIndex, -1, "stock's Next needs a selection")
            p.focusIndex = 0
            mouseClick(p.button)
            compare(p.focusIndex, 1, "then it moves on")
        }

        // a number picker (one column under its title) is never unselected
        function test_07_number_picker_unchanged() {
            var s = make(numberComp)
            compare(s.picker.focusIndex, 0)
            compare(s.picker.heading, "Steps")
        }
    }
}
