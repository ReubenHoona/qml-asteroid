// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R23-D (p-voice WO-23, row V-57): the symbol pages of the right-to-left languages as Gboard for Wear OS's
// (stock CP3A, com.google.android.inputmethod.latin res/xml):
// - ?123: Arabic, Persian and Urdu put the Arabic comma and question mark (، ؟) where , and ? are, the Latin ones
//   on a long press (wear_keymapping_body_digit.xml <if language="ar|fa|ur|az-IR">); Urdu its full stop ۔ (<if
//   language="ur">);
// - =\<: Arabic, Persian, Hebrew and Urdu have their own page, 7/7/5 (wear_ime_ar.xml etc. symbol =
//   wear_keyboard_symbol2, keyboard_7_7_5_symbol_input_area.xml, wear_keymapping_body_symbol2.xml): * @ (currency)
//   _ & - + / % = " ' / ( ) / [ ] < >; the bracket keys show the bracket and type its mirror (as text written right
//   to left shows it: softkey_arabic_left_parenthesis press_label "(" press_data ")"); the currency is the
//   language's (wear_keymapping_symbol_currency.xml: ur|ar $, fa ﷼, iw ₪);
// - every other language keeps the common pages (English: , ! ? . and 10/10/7 with the locale currency).
// No dconf is written (KeyboardLanguages._store false); the system language is set through systemLocale.
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R23Kbd"
    when: windowShown
    visible: true
    width: 384
    height: 384

    Item { id: host; anchors.fill: parent }
    Component { id: kbc; WearKeyboard { anchors.fill: parent } }
    property var kb: null

    function init() {
        KeyboardLanguages._store = false
        KeyboardLanguages._followsSystem = false
        KeyboardLanguages._chosenValue = []
        KeyboardLanguages._currentValue = ""
    }
    function cleanup() {
        if (kb) {
            kb.destroy()
            kb = null
        }
        KeyboardLanguages.systemLocale = "en_GB"
        KeyboardLanguages._chosenValue = []
        KeyboardLanguages._currentValue = ""
    }
    function open(locale) {
        KeyboardLanguages.systemLocale = locale
        kb = kbc.createObject(host, { displayOn: true })
        var k0 = kb
        tryVerify(function () { return k0.opacity === 1 && k0._slide === 0 }, 8000, "open animation done")
        return kb
    }
    function row(r) {
        return kb._bodyKeys.filter(function (k) { return k.row === r && k.t === "c" })
    }
    // what the keys of a row type, and what they show
    function typed(r) { return row(r).map(function (k) { return k.c }).join("") }
    function shown(r) { return row(r).map(function (k) { return k.lb || k.c }).join("") }
    function longPress(r, c) {
        var ks = row(r).filter(function (k) { return k.c === c })
        return ks.length === 1 && ks[0].a ? ks[0].a.join("") : ""
    }

    function test_01_arabic() {
        open("ar_EG")
        compare(kb.language, "ar")
        kb.page = 1
        compare(typed(2), "،!؟.", "?123: the Arabic comma and question mark")
        compare(longPress(2, "،"), ",", "the Latin comma on a long press")
        compare(longPress(2, "؟"), "?", "the Latin question mark on a long press")
        kb.page = 2
        compare(row(0).length, 7, "=\\<: seven keys")
        compare(typed(0), "*@$_&-+", "the first row, the dollar as Gboard's Arabic currency")
        compare(row(1).length, 7)
        compare(shown(1), "%=\"'/()", "the second row as it shows")
        compare(typed(1), "%=\"'/)(", "the brackets type their mirror")
        compare(shown(2), "[]<>", "the third row as it shows, after the 1234 key")
        compare(typed(2), "][><")
        var page = kb._bodyKeys.filter(function (k) { return k.row === 2 && k.t === "page" })
        compare(page.length, 1, "the 1234 key")
        compare(page[0].c, "1234")
        compare(longPress(1, ")"), ")}", "the long press of ( types ) and }")
    }

    function test_02_persian_urdu_hebrew() {
        open("fa_IR")
        compare(kb.language, "fa")
        kb.page = 1
        compare(typed(2), "،!؟.", "Persian ?123")
        kb.page = 2
        compare(typed(0), "*@﷼_&-+", "Persian: the rial")
        kb.destroy(); kb = null
        open("ur_PK")
        compare(kb.language, "ur-PK")
        kb.page = 1
        compare(typed(2), "،!؟۔", "Urdu ?123: its full stop")
        kb.page = 2
        compare(typed(0), "*@$_&-+", "Urdu: the dollar")
        kb.destroy(); kb = null
        open("he_IL")
        compare(kb.language, "iw")
        kb.page = 1
        compare(typed(2), ",!?.", "Hebrew ?123: the Latin marks")
        kb.page = 2
        compare(typed(0), "*@₪_&-+", "Hebrew: its own page with the shekel")
        compare(shown(1), "%=\"'/()")
    }

    function test_03_others_unchanged() {
        open("en_GB")
        kb.page = 1
        compare(typed(2), ",!?.", "English ?123")
        kb.page = 2
        compare(row(0).length, 10, "10/10/7")
        compare(typed(0).substring(0, 2), "@#")
        compare(row(1).length, 10)
        compare(typed(2), "[]/\\<>")
        kb.destroy(); kb = null
        open("de_DE")
        kb.page = 1
        compare(typed(2), ",!?.", "German ?123")
        kb.page = 2
        compare(row(0).length, 10)
    }
}
