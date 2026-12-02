/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

pragma Singleton
import QtQuick
import Nemo.Configuration
import org.asteroid.controls
import "keyboard/LanguageKeyboards.js" as KL

/*!
    \qmltype KeyboardLanguages
    \inqmlmodule org.asteroid.controls

    \brief The keyboard languages of \l WearKeyboard, as stock Gboard for
    Wear OS keeps them (CP3A): the languages its keyboard offers, the ones
    turned on (at most three, at least one) and the one in use.

    \list
    \li \l available: every language the keyboard can type, stock's
        (keyboard/LanguageKeyboards.js, generated from Gboard's keyboard
        definitions: the QWERTY, QWERTZ and AZERTY families, the Nordic,
        Spanish, Baltic and Balkan layouts, Cyrillic, Greek, Georgian,
        Arabic, Persian, Urdu and Hebrew, Thai, Lao, Khmer, Burmese,
        Amharic and Korean). Not here: stock's transliteration keyboards
        (Hindi, Marathi, Tamil, Telugu...), Japanese and Chinese, which need
        stock's conversion engines.
    \li \l enabled: the user's choice (Settings > Input methods > Languages,
        or Language settings in the keyboard's switcher;
        /org/asteroidos/keyboard/languages); until there is one, the system
        language's, as Gboard picks it (the language and region itself, else
        default_country_locales, else default_language_locales, else a
        keyboard of the language, else English (US)), so that the keyboard
        follows the system language.
    \li \l current: the language in use (the switcher's choice,
        /org/asteroidos/keyboard/language) while it is on, else the first
        one on.
    \endlist

    Nothing runs until a keyboard or the Languages page asks: the two
    dconf keys are read when this is first used.
*/
QtObject {
    id: kl

    /*! At most this many languages are on (stock: toast_max_enabled_languages, 3) */
    readonly property int maximum: 3

    /*! The tags of every language the keyboard offers (BCP 47, Gboard's: "en-GB", "iw", "in") */
    readonly property var available: {
        var out = []
        for (var i = 0; i < KL.languages.length; i++)
            out.push(KL.languages[i].tag)
        return out
    }

    /*! The system language, as a locale name ("en_NZ"); the application's (tests replace it) */
    property string systemLocale: Qt.locale().name
    // false: systemLocale is set by hand (tests); followSystem() leaves it
    property bool _followsSystem: true

    /*! Takes the system language again (an application follows a change of the system language without
        restarting: LocaleFollower sets the default locale, which no binding hears); a keyboard or a page
        calls it as it opens */
    function followSystem() {
        if (_followsSystem && systemLocale !== Qt.locale().name)
            systemLocale = Qt.locale().name
    }

    /*! The languages the system language turns on (Gboard's defaults for it) */
    readonly property var systemLanguages: defaultsFor(systemLocale)

    /*! The languages turned on: the user's choice, else the system language's */
    readonly property var enabled: {
        var chosen = _valid(_chosenValue)
        return chosen.length > 0 ? chosen : systemLanguages
    }

    /*! The language in use */
    readonly property string current: {
        var c = String(_currentValue || "")
        return enabled.indexOf(c) >= 0 ? c : (enabled.length > 0 ? enabled[0] : "en-US")
    }

    /*! The user has chosen the languages (they no longer follow the system language) */
    readonly property bool chosen: _valid(_chosenValue).length > 0

    // the two dconf keys; the raw values are kept apart (tests set them instead of writing dconf)
    property ConfigurationValue _languagesSetting: ConfigurationValue {
        key: "/org/asteroidos/keyboard/languages"
        defaultValue: []
        onValueChanged: kl._chosenValue = value
    }
    property ConfigurationValue _currentSetting: ConfigurationValue {
        key: "/org/asteroidos/keyboard/language"
        defaultValue: ""
        onValueChanged: kl._currentValue = value
    }
    property var _chosenValue: _languagesSetting.value
    property var _currentValue: _currentSetting.value
    // false: a choice is kept in this process only (tests write no dconf)
    property bool _store: true

    // the tags of a dconf list the keyboard offers, at most three, in order
    function _valid(list) {
        var out = []
        if (!list)
            return out
        for (var i = 0; i < list.length && out.length < maximum; i++) {
            var t = String(list[i])
            if (_entries.hasOwnProperty(t) && out.indexOf(t) < 0)
                out.push(t)
        }
        return out
    }

    readonly property var _entries: {
        var m = {}
        for (var i = 0; i < KL.languages.length; i++)
            m[KL.languages[i].tag] = KL.languages[i]
        return m
    }

    /*! The language's entry: {tag, kb, cap, space, digits, engine, rtl} (LanguageKeyboards.js); for a tag the
        keyboard does not offer the first of its language ("en": English (UK), "fr": French (France)), else
        English (US)'s */
    function entry(tag) {
        var t = String(tag || "")
        if (_entries.hasOwnProperty(t))
            return _entries[t]
        var lang = t.split(/[-_]/)[0]
        for (var k = 0; k < KL.languages.length; k++) {
            if (KL.languages[k].tag.split("-")[0] === lang)
                return KL.languages[k]
        }
        return _entries["en-US"]
    }

    /*! The tag the keyboard offers for tag: itself, else the one of its language alone ("ru-RU": "ru"); "" none */
    function resolve(tag) {
        var t = String(tag || "")
        if (_entries.hasOwnProperty(t))
            return t
        var lang = t.split("-")[0]
        return _entries.hasOwnProperty(lang) ? lang : ""
    }

    /*!
        The languages a system locale ("de_DE", "en_NZ", "sr_RS@latin")
        turns on, as Gboard picks them (LanguageTag, defpackage/gcm.java:
        78-92; values/arrays.xml default_country_locales and
        default_language_locales): the language and region itself, else
        the country's default ("en_NZ": English (UK)), else the language's
        ("es": Spanish (US)), else the first keyboard of the language
        ("ar_EG": Arabic), else English (US). Java's old codes are Gboard's
        ("he": "iw", "id": "in"). The C locale (no language) is the image's
        own, English (UK).
    */
    function defaultsFor(locale) {
        var name = String(locale || "").replace(/[.@].*$/, "")
        var parts = name.split(/[_-]/)
        var lang = parts[0].toLowerCase()
        if (lang === "" || lang === "c" || lang === "posix")
            return ["en-GB"]
        lang = lang === "he" ? "iw" : lang === "id" ? "in" : lang
        // the region is the last part of length 2 or 3 digits ("zh_Hant_TW": TW)
        var region = ""
        for (var i = parts.length - 1; i > 0; i--) {
            if (/^([A-Za-z]{2}|[0-9]{3})$/.test(parts[i])) {
                region = parts[i].toUpperCase()
                break
            }
        }
        if (region !== "" && _entries.hasOwnProperty(lang + "-" + region))
            return [lang + "-" + region]
        var byCountry = KL.countryDefaults[(lang + "_" + region).toLowerCase()]
        if (byCountry) {
            for (var c = 0; c < byCountry.length; c++) {
                var r = resolve(byCountry[c])
                if (r !== "")
                    return [r]
            }
        }
        var byLanguage = KL.languageDefaults[lang]
        if (byLanguage && resolve(byLanguage) !== "")
            return [resolve(byLanguage)]
        for (var k = 0; k < KL.languages.length; k++) {
            if (KL.languages[k].tag.split("-")[0] === lang)
                return [KL.languages[k].tag]
        }
        return ["en-US"]
    }

    /*! The name of a language in the system language ("English (UK)", "Deutsch (Deutschland)") */
    function name(tag) {
        return KeyboardNames.displayName(tag, systemLocale)
    }

    /*! R21 (p-voice WO-2): the languages voice typing takes (asteroid-assistant's Languages(), the watch
        recogniser's: ["en"]); null until a keyboard or a voice screen asked (once in a program) */
    property var voiceLanguages: null
    /*! Whether voice typing takes the keyboard language \a tag ("en-GB" with "en"): true, false, or undefined
        while \l voiceLanguages is not known (Gboard's check before its voice input, cro.java:650-659) */
    function voiceSupports(tag) {
        var list = voiceLanguages
        if (!list || typeof list.length !== "number")
            return undefined
        var t = String(tag || "").toLowerCase().replace(/_/g, "-")
        for (var i = 0; i < list.length; i++) {
            var l = String(list[i]).toLowerCase().replace(/_/g, "-")
            if (l !== "" && (t === l || t.indexOf(l + "-") === 0))
                return true
        }
        return false
    }
    /*! Keeps Languages()' answer (an array-like list of tags; Nemo.DBus hands a string list over as one);
        anything else leaves it unknown */
    function setVoiceLanguages(list) {
        if (!list || typeof list.length !== "number" || typeof list === "string")
            return
        var out = []
        for (var i = 0; i < list.length; i++)
            out.push(String(list[i]))
        voiceLanguages = out
    }

    /*! The space bar's label with several languages on: the language's own (stock's
        extra_value_space_label: "Ру", "العربية", "한글"), else its code in capitals ("EN"; "IN" is "ID") */
    function spaceLabel(tag) {
        var e = entry(tag)
        if (e.space)
            return e.space
        var code = String(e.tag).split("-")[0].toUpperCase()
        return code === "IN" ? "ID" : code
    }

    /*! The Languages row's summary: the names of the languages on, in order, joined by ", " */
    function summary() {
        var names = []
        for (var i = 0; i < enabled.length; i++)
            names.push(name(enabled[i]))
        return names.join(", ")
    }

    /*! Turns these languages on (the user's choice from now on): the ones offered, at most three, in order */
    function setEnabled(list) {
        var v = _valid(list)
        if (v.length === 0)
            return false
        _chosenValue = v
        if (_store)
            _languagesSetting.value = v
        return true
    }

    /*!
        Turns a language on or off as stock's switch does: false (and no
        change) when a fourth would be on (stock's toast "Maximum number of
        supported languages (3) reached") or the last one would be off
        (stock ignores it and greys that switch).
    */
    function toggle(tag, on) {
        var list = enabled.slice()
        var i = list.indexOf(tag)
        if (on) {
            if (i >= 0)
                return true
            if (list.length >= maximum)
                return false
            list.push(tag)
        } else {
            if (i < 0)
                return true
            if (list.length <= 1)
                return false
            list.splice(i, 1)
        }
        return setEnabled(list)
    }

    /*! Uses this language (the switcher) */
    function select(tag) {
        if (enabled.indexOf(tag) < 0)
            return
        _currentValue = tag
        if (_store)
            _currentSetting.value = tag
    }
}
