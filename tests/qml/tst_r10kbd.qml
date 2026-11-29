// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R10 K-05: the keyboard in the system language, from the catalogue qml-asteroid (stock's own translations,
// i18n/qml-asteroid.<locale>.ts): the keyboard's texts are Gboard's strings in that language (the switcher's
// Change Language and Language settings, the language list's title and toast, the in-call notice, the
// character limit, the toast's button), and the tags of Gboard's language_tag_display_name_map are named by
// Gboard's own string in that language (subtype_locale_*, as it is), the others by ICU as before. The
// catalogue is chosen as every program of the image chooses it (eoscatalogues.h: an English region of en_001
// reads en_GB's, another region of a language its main one); a language with none, and the C locale, show
// the English catalogue's (Gboard's values/).
// Needs the catalogues run-qemu.sh builds (SYSROOTS with lupdate and lrelease); without them it skips.
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R10Kbd"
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
        if (KeyboardNames.text("id-kbd-change-language", "de_DE") === "Change Language")
            skip("no catalogues (run-qemu.sh builds them when SYSROOTS has lupdate and lrelease)")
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
    function open() {
        kb = kbc.createObject(host, { displayOn: true })
        var k0 = kb
        tryVerify(function () { return k0.opacity === 1 && k0._slide === 0 }, 8000, "open animation done")
        return kb
    }
    function findAll(item, pred, out) {
        out = out || []
        if (pred(item)) out.push(item)
        var ch = item.children
        for (var i = 0; i < ch.length; i++) findAll(ch[i], pred, out)
        return out
    }
    function shown(text) {
        return findAll(kb, function (i) { return i.text === text && i.visible }).length
    }
    // a language of the list (its delegates are made again when the names change)
    function item(name) {
        return findAll(kb, function (i) { return i.objectName === name })[0]
    }

    // ---- the keyboard's texts ----
    function test_01_texts() {
        // Gboard's German (values-de)
        compare(KeyboardNames.text("id-kbd-change-language", "de_DE"), "Sprache ändern")
        compare(KeyboardNames.text("id-kbd-language-settings", "de_DE"), "Spracheinstellungen")
        compare(KeyboardNames.text("id-kbd-languages", "de_DE"), "Sprachen")
        compare(KeyboardNames.text("id-kbd-languages-max", "de_DE"), "Maximale Anzahl an unterstützten Sprachen erreicht (3)")
        compare(KeyboardNames.text("id-kbd-in-call", "de_DE"), "Audioaufnahme während eines Anrufs nicht möglich")
        compare(KeyboardNames.text("id-kbd-characters", "de_DE").arg(20), "20 Zeichen", "stock: a no-break space")
        compare(KeyboardNames.text("id-kbd-acknowledge", "de_DE"), "Warnung bestätigen")
        // British English (values-en-rGB) and the English (values/)
        compare(KeyboardNames.text("id-kbd-change-language", "en_GB"), "Change language")
        compare(KeyboardNames.text("id-kbd-languages-max", "en_GB"), "Maximum number of supported languages (three) reached")
        compare(KeyboardNames.text("id-kbd-change-language", "en_US"), "Change Language")
        compare(KeyboardNames.text("id-kbd-change-language", "C"), "Change Language")
        // Simplified Chinese is Gboard's values-zh
        compare(KeyboardNames.text("id-kbd-change-language", "zh_CN"), "更改语言")
    }

    function test_02_catalogue_choice() {
        compare(KeyboardNames.text("id-kbd-change-language", "en_NZ"), "Change language", "en_001: en_GB's")
        compare(KeyboardNames.text("id-kbd-change-language", "de_AT"), "Sprache ändern", "the language's main region")
        compare(KeyboardNames.text("id-kbd-change-language", "cy_GB"), "Change Language", "no catalogue: English")
        compare(KeyboardNames.text("id-kbd-no-such-text", "de_DE"), "id-kbd-no-such-text", "an unknown id: itself")
    }

    // ---- the names ----
    function test_03_names() {
        // Gboard's strings (subtype_locale_*), as they are
        compare(KeyboardNames.displayName("en-GB", "de_DE"), "Englisch (Vereinigtes Königreich)")
        compare(KeyboardNames.displayName("en-US", "de_DE"), "Englisch (USA)")
        compare(KeyboardNames.displayName("ar-AE", "de_DE"), "Arabisch (Golfregion)")
        compare(KeyboardNames.displayName("ms-MY", "en_GB"), "Malay (Latin) (Malaysia)")
        compare(KeyboardNames.displayName("ms-MY", "C"), "Malay (Latin) (Malaysia)")
        compare(KeyboardNames.displayName("tl", "en_GB"), "Filipino (Latin)")
        compare(KeyboardNames.displayName("en-US", "zh_CN"), "英语（美国）")
        compare(KeyboardNames.displayName("be-BY", "en_GB"), "Belarusian")
        // the rest: ICU's name in that language, the first letter in upper case (as before)
        compare(KeyboardNames.displayName("de-DE", "de_DE"), "Deutsch (Deutschland)")
        compare(KeyboardNames.displayName("fr-FR", "fr_FR"), "Français (France)")
        compare(KeyboardNames.displayName("ru", "en_GB"), "Russian")
        // the Languages row's summary follows the system language
        KeyboardLanguages.setEnabled(["en-GB", "ar-AE"])
        KeyboardLanguages.systemLocale = "de_DE"
        compare(KeyboardLanguages.summary(), "Englisch (Vereinigtes Königreich), Arabisch (Golfregion)")
    }

    // ---- the keyboard follows the system language ----
    function test_04_keyboard() {
        KeyboardLanguages.systemLocale = "de_DE"
        open()
        compare(kb.maxLanguagesText, "Maximale Anzahl an unterstützten Sprachen erreicht (3)")
        compare(kb.inCallText, "Audioaufnahme während eines Anrufs nicht möglich")
        kb.openLanguageSwitcher()
        compare(kb._switcherOpen, true)
        compare(shown("Sprache ändern"), 1, "the switcher's title")
        compare(shown("Spracheinstellungen"), 1, "its Language settings")
        kb.openLanguageList()
        compare(kb._languageListOpen, true)
        compare(shown("Sprachen"), 1, "the list's title")
        compare(item("keyboardLanguage-en-GB").text, "Englisch (Vereinigtes Königreich)")
        compare(item("keyboardLanguage-ar-AE").text, "Arabisch (Golfregion)")
        // a new system language: the texts follow it
        KeyboardLanguages.systemLocale = "en_GB"
        compare(kb.maxLanguagesText, "Maximum number of supported languages (three) reached")
        compare(shown("Languages"), 1)
        compare(item("keyboardLanguage-en-GB").text, "English (UK)")
        compare(item("keyboardLanguage-ar-AE").text, "Arabic (Gulf)")
    }
}
