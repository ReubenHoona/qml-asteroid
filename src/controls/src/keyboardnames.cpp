/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "keyboardnames.h"
#include "../../app/eoscatalogues.h"

#include <QCoreApplication>
#include <QLocale>
#include <QTranslator>

#include <unicode/udisplaycontext.h>
#include <unicode/uldnames.h>
#include <unicode/uloc.h>

namespace {

/*
 * Stock's language_tag_display_name_map (values/arrays.xml, the English
 * strings subtype_locale_* and language_tag_*): what is named instead of
 * the tag. short: the region's short name; a tag: the name of that one
 * (the language alone, or with its script).
 */
struct Override { const char *tag; const char *as; bool shortRegion; };
const Override OVERRIDES[] = {
    { "en-GB", "en-GB", true }, { "en-US", "en-US", true }, { "es-US", "es-US", true },
    { "be-BY", "be", false }, { "et-EE", "et", false }, { "eu-ES", "eu", false }, { "gl-ES", "gl", false },
    { "km-KH", "km", false }, { "lo-LA", "lo", false }, { "mn-MN", "mn", false }, { "th-TH", "th", false },
    { "ja-JP", "ja", false }, { "iw-IL", "he", false }, { "iw", "he", false }, { "in", "id", false },
    { "kk", "kk-Cyrl", false }, { "sr", "sr-Cyrl", false }, { "uz", "uz-Latn", false },
    { "ms-BN", "ms-Latn-BN", false }, { "ms-MY", "ms-Latn-MY", false }, { "ms-SG", "ms-Latn-SG", false },
    { "tl", "fil-Latn", false },
};

/*
 * The tags of stock's language_tag_display_name_map that the keyboard
 * offers: Gboard names them by its own string in the UI language
 * (gcm.j(), subtype_locale_*), not by ICU (gcm.C()). lupdate reads the
 * ids and the English (values/strings.xml) from the //% lines; the
 * translations are stock's (i18n/qml-asteroid.<locale>.ts).
 */
struct Name { const char *tag; const char *id; };
const Name NAMES[] = {
    //% "English (UK)"
    { "en-GB", QT_TRID_NOOP("id-kbd-name-en-gb") }, // subtype_locale_en_GB
    //% "English (US)"
    { "en-US", QT_TRID_NOOP("id-kbd-name-en-us") }, // subtype_locale_en_US
    //% "Spanish (US)"
    { "es-US", QT_TRID_NOOP("id-kbd-name-es-us") }, // subtype_locale_es_US
    //% "Arabic (Gulf)"
    { "ar-AE", QT_TRID_NOOP("id-kbd-name-ar-ae") }, // subtype_locale_ar_AE
    //% "Arabic (Bahrain)"
    { "ar-BH", QT_TRID_NOOP("id-kbd-name-ar-bh") }, // subtype_locale_ar_BH
    //% "Arabic (Algeria)"
    { "ar-DZ", QT_TRID_NOOP("id-kbd-name-ar-dz") }, // subtype_locale_ar_DZ
    //% "Arabic (Iraq)"
    { "ar-IQ", QT_TRID_NOOP("id-kbd-name-ar-iq") }, // subtype_locale_ar_IQ
    //% "Arabic (Libya)"
    { "ar-LY", QT_TRID_NOOP("id-kbd-name-ar-ly") }, // subtype_locale_ar_LY
    //% "Arabic (Morocco)"
    { "ar-MA", QT_TRID_NOOP("id-kbd-name-ar-ma") }, // subtype_locale_ar_MA
    //% "Arabic (Mauritania)"
    { "ar-MR", QT_TRID_NOOP("id-kbd-name-ar-mr") }, // subtype_locale_ar_MR
    //% "Arabic (Oman)"
    { "ar-OM", QT_TRID_NOOP("id-kbd-name-ar-om") }, // subtype_locale_ar_OM
    //% "Arabic (Saudi Arabia)"
    { "ar-SA", QT_TRID_NOOP("id-kbd-name-ar-sa") }, // subtype_locale_ar_SA
    //% "Arabic (Sudan)"
    { "ar-SD", QT_TRID_NOOP("id-kbd-name-ar-sd") }, // subtype_locale_ar_SD
    //% "Arabic (Chad)"
    { "ar-TD", QT_TRID_NOOP("id-kbd-name-ar-td") }, // subtype_locale_ar_TD
    //% "Arabic (Tunisia)"
    { "ar-TN", QT_TRID_NOOP("id-kbd-name-ar-tn") }, // subtype_locale_ar_TN
    //% "Arabic (Yemen)"
    { "ar-YE", QT_TRID_NOOP("id-kbd-name-ar-ye") }, // subtype_locale_ar_YE
    //% "Belarusian"
    { "be-BY", QT_TRID_NOOP("id-kbd-name-be-by") }, // subtype_locale_be_BY
    //% "Estonian"
    { "et-EE", QT_TRID_NOOP("id-kbd-name-et-ee") }, // subtype_locale_et_EE
    //% "Basque"
    { "eu-ES", QT_TRID_NOOP("id-kbd-name-eu-es") }, // subtype_locale_eu_ES
    //% "Persian"
    { "fa", QT_TRID_NOOP("id-kbd-name-fa") }, // subtype_locale_fa
    //% "Galician"
    { "gl-ES", QT_TRID_NOOP("id-kbd-name-gl-es") }, // subtype_locale_gl_ES
    //% "Kazakh (Cyrillic)"
    { "kk", QT_TRID_NOOP("id-kbd-name-kk") }, // subtype_locale_kk
    //% "Khmer"
    { "km-KH", QT_TRID_NOOP("id-kbd-name-km-kh") }, // subtype_locale_km_KH
    //% "Lao"
    { "lo-LA", QT_TRID_NOOP("id-kbd-name-lo-la") }, // subtype_locale_lo_LA
    //% "Mongolian"
    { "mn-MN", QT_TRID_NOOP("id-kbd-name-mn-mn") }, // subtype_locale_mn_MN
    //% "Malay (Latin) (Brunei)"
    { "ms-BN", QT_TRID_NOOP("id-kbd-name-ms-bn") }, // subtype_locale_ms_BN
    //% "Malay (Latin) (Malaysia)"
    { "ms-MY", QT_TRID_NOOP("id-kbd-name-ms-my") }, // subtype_locale_ms_MY
    //% "Malay (Latin) (Singapore)"
    { "ms-SG", QT_TRID_NOOP("id-kbd-name-ms-sg") }, // subtype_locale_ms_SG
    //% "Filipino (Latin)"
    { "tl", QT_TRID_NOOP("id-kbd-name-tl") }, // subtype_locale_tl
};

/*
 * The keyboard's own texts (WearKeyboard), Gboard's strings: the id and its
 * English for lupdate (//%), and the same English for a watch with no
 * catalogue installed.
 */
struct Text { const char *id; const char *english; };
const Text TEXTS[] = {
    //% "Change Language"
    { QT_TRID_NOOP("id-kbd-change-language"), "Change Language" }, // switch_ui_change_language
    //% "Language settings"
    { QT_TRID_NOOP("id-kbd-language-settings"), "Language settings" }, // setting_languages_verbose
    //% "Languages"
    { QT_TRID_NOOP("id-kbd-languages"), "Languages" }, // setting_languages
    //% "Maximum number of supported languages (3) reached"
    { QT_TRID_NOOP("id-kbd-languages-max"), "Maximum number of supported languages (3) reached" }, // toast_max_enabled_languages
    //% "Cannot record audio while in a call"
    { QT_TRID_NOOP("id-kbd-in-call"), "Cannot record audio while in a call" }, // audio_unavailable_error_title
    //% "%1 characters"
    { QT_TRID_NOOP("id-kbd-characters"), "%1 characters" }, // remote_input_hint_with_character_limit
    //% "Acknowledge the warning"
    { QT_TRID_NOOP("id-kbd-acknowledge"), "Acknowledge the warning" }, // fullscreen_toast_confirm_button_desc
    // R12 C-08: the screen reader's names of the keys that type no character (Gboard's content descriptions)
    //% "Delete"
    { QT_TRID_NOOP("id-kbd-key-delete"), "Delete" }, // ime_common_delete
    //% "Shift"
    { QT_TRID_NOOP("id-kbd-key-shift"), "Shift" }, // shift_key_content_desc
    //% "Shift enabled"
    { QT_TRID_NOOP("id-kbd-key-shift-on"), "Shift enabled" }, // shift_enabled_content_desc
    //% "Caps lock enabled"
    { QT_TRID_NOOP("id-kbd-key-caps-lock"), "Caps lock enabled" }, // capslock_enabled_mode_content_desc
    //% "Space"
    { QT_TRID_NOOP("id-kbd-key-space"), "Space" }, // space_key_content_desc
    //% "Use voice typing"
    { QT_TRID_NOOP("id-kbd-key-voice"), "Use voice typing" }, // voice_input_key_content_desc
    //% "Voice typing disabled"
    { QT_TRID_NOOP("id-kbd-key-voice-off"), "Voice typing disabled" }, // voice_input_disabled_key_content_desc
    // R21 (p-voice WO-2): the microphone key with a language voice typing does not take (Gboard cro.java:650-659,
    // xe.java:102-104: the notice, and the key drawn off with voice_input_disabled_key_content_desc)
    //% "Voice input not supported for %1"
    { QT_TRID_NOOP("id-kbd-voice-unsupported"), "Voice input not supported for %1" }, // voice_input_unavailable_for_language_title
    //% "Emoji button"
    { QT_TRID_NOOP("id-kbd-key-emoji"), "Emoji button" }, // emoji_button_content_desc
    //% "Symbol keyboard"
    { QT_TRID_NOOP("id-kbd-key-symbols"), "Symbol keyboard" }, // symbol_keyboard_key_content_desc
    //% "Letter keyboard"
    { QT_TRID_NOOP("id-kbd-key-letters"), "Letter keyboard" }, // letter_keyboard_key_content_desc
    //% "Close keyboard"
    { QT_TRID_NOOP("id-kbd-key-close"), "Close keyboard" }, // close_key_content_desc
    //% "Send"
    { QT_TRID_NOOP("id-kbd-key-send"), "Send" }, // send_key_content_desc
    //% "Search"
    { QT_TRID_NOOP("id-kbd-key-search"), "Search" }, // ime_common_search
    //% "Go"
    { QT_TRID_NOOP("id-kbd-key-go"), "Go" }, // go_key_content_desc
    //% "Next"
    { QT_TRID_NOOP("id-kbd-key-next"), "Next" }, // ime_common_next
    //% "Done"
    { QT_TRID_NOOP("id-kbd-key-done"), "Done" }, // ime_common_done
};

// the catalogues (build_translations installs them; tests/run-qemu.sh points a copy of the plugin at a
// folder of its own of the same length)
const char CATALOGUE_DIR[] = "/usr/share/translations/";
const char CATALOGUE[] = "qml-asteroid";

QString icuName(const QByteArray &tag, const QByteArray &ui, bool shortRegion)
{
    UErrorCode e = U_ZERO_ERROR;
    char id[ULOC_FULLNAME_CAPACITY];
    uloc_forLanguageTag(tag.constData(), id, sizeof id, nullptr, &e);
    if (U_FAILURE(e))
        return QString();
    UDisplayContext ctx[] = { UDISPCTX_STANDARD_NAMES,
                              shortRegion ? UDISPCTX_LENGTH_SHORT : UDISPCTX_LENGTH_FULL,
                              UDISPCTX_CAPITALIZATION_NONE };
    e = U_ZERO_ERROR;
    ULocaleDisplayNames *ldn = uldn_openForContext(ui.constData(), ctx, 3, &e);
    if (U_FAILURE(e))
        return QString();
    UChar buf[256];
    e = U_ZERO_ERROR;
    const int32_t n = uldn_localeDisplayName(ldn, id, buf, 256, &e);
    uldn_close(ldn);
    if (U_FAILURE(e) || n <= 0)
        return QString();
    return QString::fromUtf16(reinterpret_cast<const char16_t *>(buf), qMin(n, 256));
}

} // namespace

KeyboardNames::KeyboardNames(QObject *parent) : QObject(parent)
{
}

QString KeyboardNames::displayName(const QString &tag, const QString &uiLocale) const
{
    const QString ui = uiLocale.isEmpty() ? QLocale().name() : uiLocale;
    const QString key = ui + QLatin1Char('|') + tag;
    const auto hit = m_cache.constFind(key);
    if (hit != m_cache.constEnd())
        return *hit;
    // Gboard's own string for the tags of its map, as it is
    for (const Name &n : NAMES) {
        if (tag == QLatin1String(n.tag)) {
            const QString own = lookup(n.id, QLocale(ui).name());
            if (!own.isEmpty()) {
                m_cache.insert(key, own);
                return own;
            }
            break;
        }
    }
    QByteArray as = tag.toLatin1();
    bool shortRegion = false;
    for (const Override &o : OVERRIDES) {
        if (tag == QLatin1String(o.tag)) {
            as = o.as;
            shortRegion = o.shortRegion;
            break;
        }
    }
    QString name = icuName(as, QLocale(ui).name().toLatin1(), shortRegion);
    if (name.isEmpty())
        name = tag;
    // the first letter in upper case, in the interface's language (gcm.C)
    const int first = name.at(0).isHighSurrogate() && name.size() > 1 ? 2 : 1;
    name = QLocale(ui).toUpper(name.left(first)) + name.mid(first);
    m_cache.insert(key, name);
    return name;
}

QString KeyboardNames::text(const QString &id, const QString &uiLocale) const
{
    const QString ui = QLocale(uiLocale.isEmpty() ? QLocale().name() : uiLocale).name();
    const QByteArray key = id.toLatin1();
    const QString found = lookup(key.constData(), ui);
    if (!found.isEmpty())
        return found;
    for (const Text &t : TEXTS) {
        if (id == QLatin1String(t.id))
            return QString::fromUtf8(t.english);
    }
    return id;
}

QTranslator *KeyboardNames::catalogue(const QString &ui) const
{
    const auto hit = m_catalogues.constFind(ui);
    if (hit != m_catalogues.constEnd())
        return *hit;
    const QString dir = QString::fromLatin1(CATALOGUE_DIR);
    const QString name = QString::fromLatin1(CATALOGUE);
    auto *t = new QTranslator(const_cast<KeyboardNames *>(this));
    const bool loaded = ui == QLatin1String("en") ? t->load(name + QStringLiteral(".en"), dir)
                                                  : EosCatalogues::load(t, name, dir, QLocale(ui));
    if (!loaded) {
        delete t;
        t = nullptr;
    }
    m_catalogues.insert(ui, t);
    return t;
}

QString KeyboardNames::lookup(const char *id, const QString &ui) const
{
    // the language's catalogue, then the English one (lrelease writes the English of an untranslated id)
    for (QTranslator *t : { catalogue(ui), catalogue(QStringLiteral("en")) }) {
        if (!t)
            continue;
        const QString s = t->translate(nullptr, id);
        if (!s.isEmpty())
            return s;
    }
    return QString();
}
