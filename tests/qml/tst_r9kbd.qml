// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R9 B-13: the keyboard languages of WearKeyboard, as stock Gboard for Wear OS has them (CP3A):
// - the languages and their keys (keyboard/LanguageKeyboards.js, generated from stock's keyboard definitions):
//   QWERTZ, AZERTY, Cyrillic, Greek, Arabic and Hebrew (a symbol key for shift, right to left text), Thai (four
//   letter rows), Korean (jamo compose into syllables), each with its long press sets, shifted keys and digits;
// - KeyboardLanguages: the system language's keyboard by default (Gboard's default_country_locales and
//   default_language_locales), the user's choice (at most three, the last one stays), the language in use;
// - KeyboardNames: the names in the system language (ICU), with stock's short forms;
// - the switcher (a long press on space, whatever the number of languages) and its Language settings list;
// - the word list follows the language (English only on the image; none: no suggestions).
// No dconf is written (KeyboardLanguages._store false); the system language is set through systemLocale.
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R9Kbd"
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
        KeyboardLanguages.systemLocale = "en_GB"
        KeyboardLanguages._chosenValue = []
        KeyboardLanguages._currentValue = ""
    }
    function cleanup() {
        mouseRelease(tc, 1, 1)
        if (kb) {
            kb.destroy()
            kb = null
        }
        KeyboardLanguages._chosenValue = []
        KeyboardLanguages._currentValue = ""
    }
    function open(props) {
        var p = props || {}
        if (p.displayOn === undefined) p.displayOn = true
        kb = kbc.createObject(host, p)
        var k0 = kb
        tryVerify(function () { return k0.opacity === 1 && k0._slide === 0 }, 8000, "open animation done")
        return kb
    }
    function letters(r) {
        return kb._bodyKeys.filter(function (k) { return k.row === r && k.t === "c" }).map(function (k) { return k.c }).join("")
    }
    function key(t, c) {
        for (var i = 0; i < kb._allKeys.length; i++) {
            var k = kb._allKeys[i]
            if (k.t === t && (c === undefined || k.c === c))
                return k
        }
        return null
    }
    function cx(k) { return k.x + k.w / 2 }
    function cy(k) { return k.y + k.h / 2 }
    function findAll(item, pred, out) {
        out = out || []
        if (pred(item)) out.push(item)
        var ch = item.children
        for (var i = 0; i < ch.length; i++) findAll(ch[i], pred, out)
        return out
    }

    // ---- what the keyboard offers ----
    function test_01_languages_offered() {
        var a = KeyboardLanguages.available
        compare(a.length, 80, "stock's Wear languages but transliteration, Japanese, Chinese and the variants")
        var want = ["en-GB", "en-US", "de-DE", "fr-FR", "fr-CA", "es-ES", "es-419", "it-IT", "pt-BR", "pt-PT", "nl", "nl-BE",
                    "da", "sv", "nb", "fi", "pl", "cs", "sk", "hu", "ro", "hr", "sl", "lt", "lv", "tr", "az-AZ", "ru", "uk",
                    "bg", "sr", "mk", "be-BY", "kk", "el", "ka", "ar", "fa", "iw", "ur-PK", "th", "km-KH", "lo-LA", "my",
                    "am", "ko", "vi", "in", "ms-MY", "ca", "gl-ES", "eu-ES"]
        for (var i = 0; i < want.length; i++)
            verify(a.indexOf(want[i]) >= 0, want[i] + " offered")
        var none = ["ja-JP", "zh-CN", "zh-TW", "hi-XT", "ta-XT", "en-US-9key"]
        for (var j = 0; j < none.length; j++)
            verify(a.indexOf(none[j]) < 0, none[j] + " not offered")
    }

    // ---- the keyboard follows the system language (Gboard's defaults) ----
    function test_02_system_language_defaults() {
        var cases = {
            "en_GB": "en-GB", "en_US": "en-US", "en_NZ": "en-GB", "en_AU": "en-GB", "en_IN": "en-GB", "en_IE": "en-US",
            "en_CA": "en-US", "de_DE": "de-DE", "fr_FR": "fr-FR", "es_ES": "es-ES", "es_AR": "es-419", "it_IT": "it-IT",
            "pt_BR": "pt-BR", "pt_PT": "pt-PT", "nl_NL": "nl", "nl_BE": "nl-BE", "nb_NO": "nb", "sv_SE": "sv",
            "da_DK": "da", "fi_FI": "fi", "pl_PL": "pl", "cs_CZ": "cs", "sk_SK": "sk", "hu_HU": "hu", "ro_RO": "ro",
            "hr_HR": "hr", "lt_LT": "lt", "tr_TR": "tr", "az_AZ": "az-AZ", "ru_RU": "ru", "ru_UA": "ru", "uk_UA": "uk",
            "el_GR": "el", "ka_GE": "ka", "ar_EG": "ar", "he_IL": "iw", "fa_IR": "fa", "th_TH": "th", "ko_KR": "ko",
            "vi_VN": "vi", "id_ID": "in", "ms_MY": "ms-MY", "ca_ES": "ca", "gl_ES": "gl-ES",
            "ja_JP": "en-US", "zh_CN": "en-US", "zh_TW": "en-US", "hi_IN": "en-US", "ta_IN": "en-US",
            "ast_ES": "en-US", "eo": "en-US", "C": "en-GB", "en_GB.UTF-8": "en-GB"
        }
        for (var loc in cases)
            compare(KeyboardLanguages.defaultsFor(loc).join(","), cases[loc], loc)
        KeyboardLanguages.systemLocale = "de_DE"
        compare(KeyboardLanguages.enabled.join(","), "de-DE", "unchosen: the system language's")
        compare(KeyboardLanguages.current, "de-DE")
        compare(KeyboardLanguages.chosen, false)
        open({})
        compare(kb.language, "de-DE", "the keyboard opens in it")
        compare(letters(0), "qwertzuiop", "QWERTZ")
        KeyboardLanguages.systemLocale = "fr_FR"
        compare(kb.language, "fr-FR", "and follows a change of the system language")
        compare(letters(0), "azertyuiop", "AZERTY")
    }

    // ---- the keys of the families ----
    function test_03_layouts() {
        KeyboardLanguages.systemLocale = "de_DE"
        open({ autoCapitalize: false })
        compare(letters(1), "asdfghjkl")
        compare(letters(2), "yxcvbnm")
        compare(key("shift") !== null, true)
        KeyboardLanguages.systemLocale = "fr_FR"
        compare(letters(1), "qsdfghjklm", "AZERTY's second row")
        compare(letters(2), "wxcvbn'")
        KeyboardLanguages.systemLocale = "ru_RU"
        compare(letters(0), "йцукенгшщзх")
        compare(letters(1), "фывапролджэ")
        compare(letters(2), "ячсмитьбю", "Russian 11/11/9")
        KeyboardLanguages.systemLocale = "el_GR"
        compare(letters(0), ";ςερτυθιοπ", "Greek")
        KeyboardLanguages.systemLocale = "sv_SE"
        compare(letters(0), "qwertyuiopå", "Nordic 11 keys")
        compare(letters(1), "asdfghjklöä")
        // the row keys share the row: 11 keys narrower than 10
        var w11 = kb._bodyKeys.filter(function (k) { return k.row === 0 })[0].w
        KeyboardLanguages.systemLocale = "en_GB"
        var w10 = kb._bodyKeys.filter(function (k) { return k.row === 0 })[0].w
        verify(w11 < w10, "11 keys a row are narrower: " + w11 + " < " + w10)
        compare(kb._m.rows, 4)
    }

    function test_04_arabic_hebrew() {
        KeyboardLanguages.systemLocale = "ar_EG"
        open({})
        compare(kb.language, "ar")
        compare(letters(0), "ضصثقفغعهخحج", "Arabic 11/11/10")
        compare(letters(2).length, 10)
        compare(key("shift"), null, "no shift: a symbol key in its place")
        var sym = kb._bodyKeys.filter(function (k) { return k.row === 3 && k.t === "c" })
        compare(sym.length, 1, "the bottom row's symbol key")
        compare(sym[0].c, ".")
        compare(sym[0].kind, "borderless")
        compare(kb.autoCapitalize, false, "no capitals")
        compare(kb.shift, 0)
        // right to left: the text before the cursor on the right
        compare(kb._rtlText, true, "an empty field in Arabic runs right to left")
        kb.insert("سلام")
        compare(kb._rtlText, true)
        compare(kb._line.rtl, true)
        var line = kb._line
        tryVerify(function () { return line.lead > 0 })
        verify(Math.abs(kb._cursorBar.x - (line.width - line.lead)) < 2,
               "the text from the right edge, the cursor at its left end: " + kb._cursorBar.x + " " + line.width + " " + line.lead)
        verify(kb._cursorBar.x > line.width / 2, "on the right half")
        // Arabic digits on ?123
        kb.page = 1
        compare(key("c", "١") !== null, true, "Arabic-Indic digits")
        kb.page = 0
        // Hebrew
        KeyboardLanguages.systemLocale = "he_IL"
        compare(kb.language, "iw")
        compare(letters(1), "שדגכעיחלךף", "Hebrew")
        compare(key("shift"), null)
        // a Latin text in an Arabic keyboard runs left to right
        KeyboardLanguages.systemLocale = "ar_EG"
        kb.text = "hello"
        compare(kb._rtlText, false)
    }

    function test_05_four_letter_rows() {
        KeyboardLanguages.systemLocale = "th_TH"
        open({})
        compare(kb.language, "th")
        compare(kb._m.rows, 5, "four letter rows and the bottom row")
        verify(Math.abs(kb._m.rowH - kb._m.body / 5) < 0.01, "rows of a fifth of the body")
        compare(kb._bodyKeys.filter(function (k) { return k.row === 0 }).length, 12)
        compare(kb._bodyKeys.filter(function (k) { return k.row === 3 }).length, 10)
        // the bottom row at the bottom of the body
        var sp = key("space")
        verify(Math.abs(sp.y + sp.h - kb._m.bodyBottom) < 1, "the space key at the bottom: " + (sp.y + sp.h))
        // ?123 has its own four rows
        kb.page = 1
        compare(kb._m.rows, 4)
        compare(key("c", "1") !== null, true)
    }

    // ---- long press and shift ----
    function longPress(k) {
        mousePress(kb, cx(k), cy(k))
        wait(400)
        var items = kb._alternatives.items.slice()
        mouseRelease(kb, cx(k), cy(k))
        return items
    }
    function test_06_long_press_and_shift() {
        KeyboardLanguages.systemLocale = "de_DE"
        open({ autoCapitalize: false })
        var u = key("c", "u")
        compare(longPress(u).join(""), "üuûùúū", "German u: ü first, the key merged at 1 (merge_index)")
        compare(kb.text, "ü", "the release types the first")
        kb.shift = 1
        compare(longPress(key("c", "u")).join(""), "ÜUÛÙÚŪ", "shifted: stock's upper set")
        KeyboardLanguages.systemLocale = "en_GB"
        kb.text = ""
        kb.shift = 0
        compare(longPress(key("c", "s")).join(""), "sSß")
        kb.shift = 1
        compare(longPress(key("c", "s")).join(""), "Ssß", "stock's upper set swaps the case")
        kb.shift = 0
        compare(longPress(key("c", "q")).length, 0, "q has none")
        // Turkish: shift i is İ, long press i has ı
        KeyboardLanguages.systemLocale = "tr_TR"
        kb.text = ""
        kb.shift = 0
        var i = key("c", "i")
        verify(longPress(i).indexOf("ı") >= 0, "dotless i")
        kb.text = ""
        kb.shift = 1
        compare(kb._label(i), "İ")
        mouseClick(kb, cx(i), cy(i))
        compare(kb.text, "İ")
    }

    // ---- Korean ----
    function typeAll(seq) {
        for (var i = 0; i < seq.length; i++)
            kb.typeKey(seq.charAt(i))
    }
    function test_07_hangul() {
        KeyboardLanguages.systemLocale = "ko_KR"
        open({})
        compare(kb.language, "ko")
        compare(kb.autoCapitalize, false)
        compare(letters(0), "ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "2-set")
        var cases = [["ㅎㅏㄴㄱㅡㄹ", "한글"], ["ㄷㅏㄹㄱ", "닭"], ["ㄷㅏㄹㄱㅏ", "달가"], ["ㄱㅗㅏ", "과"],
                     ["ㅇㅏㄴㄴㅕㅇ", "안녕"], ["ㄱㅏㅂㅅㅣ", "갑시"]]
        for (var c = 0; c < cases.length; c++) {
            kb.text = ""
            typeAll(cases[c][0])
            compare(kb.text, cases[c][1], cases[c][0])
        }
        kb.text = ""
        typeAll("ㅎㅏㄴㄱㅡㄹ")
        kb.backspace()
        compare(kb.text, "한그", "delete takes the last jamo")
        kb.backspace()
        compare(kb.text, "한ㄱ")
        kb.backspace()
        compare(kb.text, "한")
        kb.backspace()
        compare(kb.text, "", "a written syllable goes whole")
        // shift types the double consonant
        kb.shift = 1
        var b = key("c", "ㅂ")
        compare(kb._label(b), "ㅃ")
        mouseClick(kb, cx(b), cy(b))
        compare(kb.text, "ㅃ")
        kb.typeKey("ㅏ")
        compare(kb.text, "빠")
        // a space ends the syllable: the next jamo starts a new one
        kb.typeSpace()
        kb.typeKey("ㅏ")
        compare(kb.text, "빠 ㅏ")
        // a cursor move ends it too
        kb.text = ""
        typeAll("ㄱㅏ")
        kb.moveCursor(-1)
        kb.moveCursor(1)
        kb.typeKey("ㄴ")
        compare(kb.text, "가ㄴ")
        compare(KeyboardLanguages.spaceLabel("ko"), "한글")
    }

    // ---- names ----
    function test_08_names() {
        compare(KeyboardNames.displayName("en-GB", "en_GB"), "English (UK)")
        compare(KeyboardNames.displayName("en-US", "en_GB"), "English (US)")
        compare(KeyboardNames.displayName("de-DE", "en_GB"), "German (Germany)")
        compare(KeyboardNames.displayName("de-DE", "de_DE"), "Deutsch (Deutschland)")
        compare(KeyboardNames.displayName("fr-FR", "fr_FR"), "Français (France)", "first letter in upper case")
        compare(KeyboardNames.displayName("iw", "en_GB"), "Hebrew")
        compare(KeyboardNames.displayName("sr", "en_GB"), "Serbian (Cyrillic)")
        compare(KeyboardNames.displayName("be-BY", "en_GB"), "Belarusian", "stock leaves the region out")
        compare(KeyboardNames.displayName("ru", "en_GB"), "Russian")
        compare(KeyboardLanguages.name("es-419"), "Spanish (Latin America)")
        compare(KeyboardLanguages.spaceLabel("de-DE"), "DE")
        compare(KeyboardLanguages.spaceLabel("in"), "ID")
        compare(KeyboardLanguages.spaceLabel("ru"), "Ру")
    }

    // a row of the language list, scrolled to the middle and tapped
    function tapInList(item) {
        var f = kb._languageFlick
        wait(30)   // the column lays its rows out on the next frame
        var y = item.mapToItem(kb, 0, 0).y + f.contentY
        f.contentY = Math.max(0, Math.min(f.contentHeight - f.height, y - f.height / 2 + item.height / 2))
        wait(30)
        var p = item.mapToItem(kb, item.width / 2, item.height / 2)
        mouseClick(kb, p.x, p.y)
    }

    // ---- choosing, switching ----
    function test_09_enabled_and_switcher() {
        compare(KeyboardLanguages.toggle("de-DE", true), true)
        compare(KeyboardLanguages.enabled.join(","), "en-GB,de-DE", "the system language's, then the one turned on")
        compare(KeyboardLanguages.chosen, true)
        KeyboardLanguages.systemLocale = "fr_FR"
        compare(KeyboardLanguages.enabled.join(","), "en-GB,de-DE", "a choice no longer follows the system")
        compare(KeyboardLanguages.name("de-DE"), "Allemand (Allemagne)", "the names do: in French")
        KeyboardLanguages.systemLocale = "en_GB"
        compare(KeyboardLanguages.toggle("ru", true), true)
        compare(KeyboardLanguages.toggle("el", true), false, "at most three")
        compare(KeyboardLanguages.enabled.length, 3)
        compare(KeyboardLanguages.toggle("en-GB", false), true)
        compare(KeyboardLanguages.toggle("de-DE", false), true)
        compare(KeyboardLanguages.toggle("ru", false), false, "the last one stays")
        compare(KeyboardLanguages.enabled.join(","), "ru")
        compare(KeyboardLanguages.summary(), "Russian")
        KeyboardLanguages.setEnabled(["en-GB", "de-DE"])
        compare(KeyboardLanguages.summary(), "English (UK), German (Germany)")
        open({})
        compare(kb.languages.length, 2)
        compare(kb._multiLanguage, true)
        compare(findAll(kb, function (i) { return i.text === "EN" && i.visible }).length, 1, "the code on space")
        // the switcher: a long press on space
        var sp = key("space")
        mousePress(kb, cx(sp), cy(sp))
        wait(400)
        compare(kb._switcherOpen, true)
        mouseRelease(kb, cx(sp), cy(sp))
        compare(kb.text, "")
        kb.chooseLanguage("de-DE")
        compare(kb.language, "de-DE")
        compare(KeyboardLanguages.current, "de-DE", "kept for the next keyboard")
        compare(letters(0), "qwertzuiop")
        compare(findAll(kb, function (i) { return i.text === "DE" && i.visible }).length, 1)
        // one language: the switcher still opens (stock)
        KeyboardLanguages.setEnabled(["en-GB"])
        compare(kb.language, "en-GB", "the language in use went off: the first one on")
        compare(kb._multiLanguage, false)
        sp = key("space")
        mousePress(kb, cx(sp), cy(sp))
        wait(400)
        compare(kb._switcherOpen, true, "the switcher with one language")
        mouseRelease(kb, cx(sp), cy(sp))
        // Language settings: stock's list in the keyboard
        kb.openLanguageList()
        compare(kb._languageListOpen, true)
        compare(kb._switcherOpen, false)
        var only = findChild(kb, "keyboardLanguage-en-GB")
        verify(only !== null)
        compare(only.checked, true)
        compare(only.enabled, false, "the only one on is greyed")
        var ru = findChild(kb, "keyboardLanguage-ru")
        verify(ru !== null)
        compare(ru.text, "Russian")
        tapInList(ru)
        compare(KeyboardLanguages.enabled.join(","), "en-GB,ru")
        compare(ru.checked, true)
        compare(only.enabled, true, "two on: either can go")
        tapInList(findChild(kb, "keyboardLanguage-el"))
        tapInList(findChild(kb, "keyboardLanguage-fr-FR"))
        compare(KeyboardLanguages.enabled.length, 3, "the fourth refused")
        compare(findChild(kb, "keyboardLanguage-fr-FR").checked, false)
        compare(findChild(kb, "keyboardNotice").visible, true, "stock's toast")
        compare(findChild(kb, "keyboardNoticeText").text, KeyboardNames.text("id-kbd-languages-max", "en_GB"))
        // the list is sorted by name
        var names = kb._listLanguages.map(function (l) { return l.name })
        var sorted = names.slice().sort(function (a, b) { return a.localeCompare(b) })
        compare(names.join("|"), sorted.join("|"))
        kb.forceActiveFocus()
        keyClick(Qt.Key_Back)
        compare(findChild(kb, "keyboardNotice").visible, false, "back: the toast first")
        compare(kb._languageListOpen, true)
        keyClick(Qt.Key_Back)
        compare(kb._languageListOpen, false, "then the list")
        compare(kb.text, "")
    }

    // ---- word lists ----
    function test_10_word_lists() {
        open({})
        compare(kb._predictor.language, "en-GB")
        tryVerify(function () { return kb._predictor.available }, 15000, "the English list")
        kb.insert("hel")
        verify(kb.suggestions.length > 0, "English suggestions")
        kb.text = "Hello. "
        verify(kb.suggestions.length > 0, "English next words (the starts of sentences)")
        KeyboardLanguages.systemLocale = "de_DE"
        compare(kb._predictor.language, "de-DE")
        wait(200)
        compare(kb._predictor.available, false, "no German list in the image")
        kb.text = "hal"
        compare(kb.suggestions.length, 0, "no suggestions without a list")
        kb.text = "Hallo. "
        compare(kb.suggestions.length, 0, "no English next words in German")
        compare(kb.glideActive, false)
    }

    // ---- a password stays Latin ----
    function test_11_password() {
        KeyboardLanguages.systemLocale = "ru_RU"
        open({ echoMode: TextInput.Password })
        compare(letters(0), "qwertyuiop", "stock's ASCII password keyboard")
        compare(kb._m.rows, 4)
        var sp = key("space")
        mousePress(kb, cx(sp), cy(sp))
        wait(400)
        compare(kb._switcherOpen, false, "no switcher in a password field")
        mouseRelease(kb, cx(sp), cy(sp))
    }

    // ---- pictures (shots/r9kbd-*.png): the keyboards of the families, the switcher, the list ----
    function test_12_pictures() {
        var langs = [["de_DE", "de"], ["fr_FR", "fr"], ["ru_RU", "ru"], ["el_GR", "el"], ["ar_EG", "ar"],
                     ["he_IL", "iw"], ["th_TH", "th"], ["ko_KR", "ko"], ["ka_GE", "ka"], ["sv_SE", "sv"]]
        open({})
        for (var i = 0; i < langs.length; i++) {
            KeyboardLanguages.systemLocale = langs[i][0]
            kb.text = ""
            kb.shift = 0
            wait(100)
            var img = grabImage(tc)
            img.save("shots/r9kbd-" + langs[i][1] + ".png")
            verify(img.width === 384)
        }
        KeyboardLanguages.systemLocale = "ar_EG"
        kb.insert("مرحبا بك")
        wait(100)
        grabImage(tc).save("shots/r9kbd-ar-text.png")
        KeyboardLanguages.systemLocale = "en_GB"
        KeyboardLanguages.setEnabled(["en-GB", "de-DE", "ru"])
        kb.text = ""
        wait(100)
        grabImage(tc).save("shots/r9kbd-three.png")
        kb.openLanguageSwitcher()
        wait(100)
        grabImage(tc).save("shots/r9kbd-switcher.png")
        kb.openLanguageList()
        wait(200)
        grabImage(tc).save("shots/r9kbd-list.png")
    }
}
