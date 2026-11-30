// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R11 K-05: the controls' own texts in the program's language. They were qsTr() texts no catalogue had (English
// in every language); now they are ids of the catalogue qml-asteroid (stock's own translations: the Material 3
// pickers' and dialogs' strings, Gboard's emoji and voice texts, SysUI's colorways) that ControlTexts installs
// into every program that imports the controls, with its English built in, so no id ever shows raw.
// test_02 to test_04 need the catalogues run-qemu.sh builds (SYSROOTS with lupdate and lrelease); without them they
// skip. The run's locale is C: the English built in.
// run-qemu: mocks
import QtQuick
import QtTest
import org.asteroid.controls
import VoiceTest

Item {
    id: top
    width: 384
    height: 384

    Item { id: host; anchors.fill: parent }

    Component { id: timeComp; TimePicker { anchors.fill: parent; type: "hms" } }
    Component { id: time12Comp; TimePicker { anchors.fill: parent; type: "12h" } }
    Component { id: dateComp; DatePicker { anchors.fill: parent } }
    Component { id: durationComp; NumberPicker { anchors.fill: parent; duration: true } }
    Component { id: alertComp; AlertDialog { anchors.fill: parent; title: "T" } }
    Component { id: infoComp; AlertDialog { anchors.fill: parent; title: "T"; buttons: "info" } }
    Component { id: confirmationComp; Confirmation { anchors.fill: parent } }
    Component { id: swipeComp; SwipeToReveal { width: 384; height: 100 } }
    Component { id: emojiComp; EmojiPage { anchors.fill: parent } }

    TestCase {
        id: tc
        name: "R11K05"
        when: windowShown

        function init() {
            Backend.reset()
        }
        function cleanup() {
            for (var i = host.children.length - 1; i >= 0; i--)
                host.children[i].destroy()
            wait(0)
            ControlTexts.useLanguage("")
        }
        function findAll(item, pred, out) {
            out = out || []
            if (pred(item)) out.push(item)
            var ch = item.children
            for (var i = 0; i < ch.length; i++) findAll(ch[i], pred, out)
            return out
        }
        function labels(picker) {
            var out = []
            for (var i = 0; i < picker.columns.length; i++)
                out.push(picker.columns[i].label)
            return out.join(",")
        }
        // the dialog's buttons, as the screen reader names them
        function names(a) {
            return a.info ? a.infoButton.Accessible.name
                          : a.dismissButton.Accessible.name + "," + a.confirmButton.Accessible.name
        }
        function voice() {
            return Qt.createQmlObject('import QtQuick; import org.asteroid.controls; VoiceInput { anchors.fill: parent }', host)
        }
        function german() {
            if (!ControlTexts.useLanguage("de_DE"))
                skip("no catalogues (run-qemu.sh builds them when SYSROOTS has lupdate and lrelease)")
            compare(ControlTexts.language, "de_DE")
        }

        // ---- the English built in: the same texts as before, as ids ----
        function test_01_english() {
            compare(ControlTexts.language, "", "C: no catalogue")
            compare(qsTrId("id-ctl-time-picker-hour"), "Hour")
            compare(qsTrId("id-ctl-voice-result").arg("hi"), "Voice input result is hi")
            compare(qsTrId("id-ctl-no-such-text"), "id-ctl-no-such-text", "an unknown id: itself")
            compare(labels(timeComp.createObject(host)), "Hour,Minute,Second")
            compare(labels(time12Comp.createObject(host)).split(",").sort().join(","), "Hour,Minute,Period")
            compare(labels(dateComp.createObject(host)).split(",").sort().join(","), "Day,Month,Year")
            compare(labels(durationComp.createObject(host)), "Hour,Minute,Second")
            var a = alertComp.createObject(host)
            compare(names(a), "Dismiss,Confirm")
            compare(names(infoComp.createObject(host)), "OK")
            var c = confirmationComp.createObject(host)
            c.show("", "openOnPhone")
            compare(c.text, "Check your phone")
            compare(swipeComp.createObject(host).primaryText, "Clear")
            var e = emojiComp.createObject(host)
            compare(e._names.join(","), "Recents,Smileys and Emotions,People,Animals and nature,Food and drink,"
                    + "Travel and places,Activities and events,Objects,Symbols,Flags")
            compare(e.emptyRecentText, "You haven't used any emojis yet")
            var v = voice()
            compare(v.speakNowText, "Speak now")
            compare(v.restartText, "Didn’t catch that. Try speaking again")
            compare(v.inCallText, "Cannot record audio while in a call")
            var p = []
            for (var i = 0; i < Theme.colorPresets.length; i++)
                p.push(Theme.colorPresets[i].name)
            compare(p.join(","), "Moonstone,Ivy,Porcelain,Iris,Lemongrass,Jade,Indigo,Peony")
            // the program's own context-based and id-based lookups are not answered by the controls
            compare(qsTr("Hour"), "Hour")
        }

        // ---- stock's German (the wear_m3c strings, Gboard's, SysUI's) ----
        function test_02_german() {
            german()
            compare(labels(timeComp.createObject(host)), "Stunde,Minute,Sekunde")
            compare(labels(time12Comp.createObject(host)).split(",").sort().join(","), "Minute,Stunde,Zeitraum")
            compare(labels(dateComp.createObject(host)).split(",").sort().join(","), "Jahr,Monat,Tag")
            compare(names(alertComp.createObject(host)), "Schließen,Bestätigen")
            var c = confirmationComp.createObject(host)
            c.show("", "openOnPhone")
            compare(c.text, "Smartphone prüfen")
            var e = emojiComp.createObject(host)
            compare(e._names[1], "Smileys und Emotionen")
            compare(e.emptyRecentText, "Du hast noch keine Emojis verwendet")
            var v = voice()
            compare(v.speakNowText, "Jetzt sprechen")
            compare(v.resultDescription.indexOf("Ergebnis der Spracheingabe: "), 0)
            compare(Theme.colorPresets[2].name, "Porzellan")
        }

        // ---- a language change: what is on screen follows (the bindings evaluated again) ----
        function test_03_follows() {
            var d = dateComp.createObject(host)
            var s = swipeComp.createObject(host)
            compare(labels(d).split(",").sort().join(","), "Day,Month,Year")
            german()
            compare(labels(d).split(",").sort().join(","), "Jahr,Monat,Tag")
            compare(s.primaryText, "Entfernen")
            ControlTexts.useLanguage("")
            compare(labels(d).split(",").sort().join(","), "Day,Month,Year")
            compare(s.primaryText, "Clear")
        }

        // ---- the catalogue as every program chooses it (eoscatalogues.h) ----
        function test_04_choice() {
            german()
            verify(ControlTexts.useLanguage("de_AT"), "de_AT: de_DE's catalogue")
            compare(qsTrId("id-ctl-date-picker-day"), "Tag")
            verify(ControlTexts.useLanguage("en_GB"))
            compare(qsTrId("id-ctl-voice-initializing"), "Initialising…", "stock's en-GB")
            verify(ControlTexts.useLanguage("en_NZ"), "en_001: en_GB's")
            compare(qsTrId("id-ctl-voice-initializing"), "Initialising…")
            verify(!ControlTexts.useLanguage("cy_GB"), "no catalogue")
            compare(ControlTexts.language, "")
            compare(qsTrId("id-ctl-date-picker-day"), "Day", "the English built in")
            // the keyboard's texts are still the keyboard's (KeyboardNames, the system language)
            compare(KeyboardNames.text("id-kbd-change-language", "de_DE"), "Sprache ändern")
        }
    }
}
