// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R13: a time picker's columns as stock's Material 3 TimePicker says them to the screen reader. Stock
// (androidx.wear.compose.material3 TimePicker, deskclock gne.java / auf.java, cki.z): with a column selected, each
// column's content description is its value with its plural, wear_m3c_time_picker_{hours,minutes,seconds}_content_
// description ("7 Hours", "1 Minute"); the 12 hour column says 1 .. 12 (its option + the offset 1). Before, the
// column said its label and the digits it shows ("Hour, 07"). Other pickers (a number picker's, a date picker's
// columns) keep the label and the value. The English built in has both English forms; another language takes
// stock's own plural forms (de_DE, ru: test_03 needs the catalogues run-qemu.sh builds; without them it skips).
// The run's locale is C: the English built in.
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
            TimePicker { id: tp; anchors.fill: parent; type: tr.type; hour: 7; minute: 1; second: 30 }
            ScreenReaderAgent { id: agent; root: tr }
        }
    }
    Component {
        id: plainComp
        Item {
            id: pr
            width: 384; height: 384
            property alias agent: agent
            property alias group: group
            PickerGroup {
                id: group
                anchors.fill: parent
                columns: [group.twoDigitColumn("Hour", 24, function () { return 7 }),
                          group.twoDigitColumn("Minute", 60, function () { return 30 })]
            }
            ScreenReaderAgent { id: agent; root: pr }
        }
    }

    TestCase {
        id: tc
        name: "R13Picker"
        when: windowShown

        function cleanup() {
            ControlTexts.useLanguage("")
        }
        function make(type) {
            var s = createTemporaryObject(timeComp, top, { type: type })
            waitForRendering(s)
            return s
        }

        // the English built in: stock's English plurals
        function test_01_time_picker_says_the_value() {
            compare(qsTrId("id-ctl-time-picker-hours-value", 7), "7 Hours")
            compare(qsTrId("id-ctl-time-picker-hours-value", 1), "1 Hour")
            compare(qsTrId("id-ctl-time-picker-minutes-value", 1), "1 Minute")
            compare(qsTrId("id-ctl-time-picker-seconds-value", 0), "0 Seconds")
            var s = make("hms")
            var n = s.agent.focusOn(s.picker.pickerAt(0))
            compare(n.role, "picker")
            compare(n.name, "7 Hours", "stock's \"7 Hours\", not \"Hour, 07\"")
            compare(n.description, "", "the value is the name")
            n = s.agent.focusOn(s.picker.pickerAt(1))
            compare(n.name, "1 Minute")
            n = s.agent.focusOn(s.picker.pickerAt(2))
            compare(n.name, "30 Seconds")
            // the click label and the input focus of R12 stay
            compare(n.inputFocused, false)
            compare(n.clickLabel, "Adjust the value")
        }

        // the value follows the column; the 12 hour column says 1 .. 12; 24 hours says 0 .. 23
        function test_02_follows_the_value() {
            var s = make("24h")
            var col = s.picker.pickerAt(0)
            compare(s.agent.focusOn(col).name, "7 Hours")
            col.selectedOption = 1
            compare(s.agent.current().name, "1 Hour")
            col.selectedOption = 0
            compare(s.agent.current().name, "0 Hours")
            var t = make("12h")
            // 7 o'clock: the option 6 of 1 .. 12
            var h = null
            for (var i = 0; i < 3; i++) {
                var c = t.picker.pickerAt(i)
                if (c && c.count === 12)
                    h = c
            }
            verify(h !== null, "the 12 hour column")
            compare(h.selectedOption, 6)
            compare(t.agent.focusOn(h).name, "7 Hours")
            h.selectedOption = 0
            compare(t.agent.current().name, "1 Hour")
            h.selectedOption = 11
            compare(t.agent.current().name, "12 Hours")
        }

        // another language: stock's own forms (Russian: one, few, many)
        function test_03_plural_forms_of_the_language() {
            if (!ControlTexts.useLanguage("de_DE"))
                skip("no catalogues (run-qemu.sh builds them when SYSROOTS has lupdate and lrelease)")
            compare(qsTrId("id-ctl-time-picker-hours-value", 1), "1 Stunde")
            compare(qsTrId("id-ctl-time-picker-hours-value", 7), "7 Stunden")
            var s = make("hms")
            // the agent's text has its spaces simplified (stock's no-break space is a space there)
            compare(s.agent.focusOn(s.picker.pickerAt(1)).name, "1 Minute")
            verify(ControlTexts.useLanguage("ru"))
            compare(qsTrId("id-ctl-time-picker-hours-value", 1), "1 час")
            compare(qsTrId("id-ctl-time-picker-hours-value", 2), "2 часа")
            compare(qsTrId("id-ctl-time-picker-hours-value", 5), "5 часов")
            compare(qsTrId("id-ctl-time-picker-hours-value", 21), "21 час")
            compare(qsTrId("id-ctl-time-picker-minutes-value", 22), "22 минуты")
        }

        // a picker group of another kind keeps its label and the value it shows (R12)
        function test_04_other_pickers_unchanged() {
            var s = createTemporaryObject(plainComp, top)
            waitForRendering(s)
            var n = s.agent.focusOn(s.group.pickerAt(0))
            compare(n.name, "Hour")
            compare(n.description, "07")
        }
    }
}
