/*
 * Copyright (C) 2026 eos-mainline contributors
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "controltexts.h"
#include "../../app/eoscatalogues.h"

#include <QCoreApplication>
#include <QEvent>
#include <QLocale>
#include <QQmlEngine>
#include <QTranslator>

#include <cstring>

namespace {

/*
 * The controls' texts: the id, stock's English (the //% text lupdate reads, and the English built in) and,
 * in the comment, the stock string it is (the matcher fills i18n/qml-asteroid.<locale>.ts with that
 * string's translations: tools of pkg/R11-ui). A plural (QT_TRID_N_NOOP, qsTrId(id, n)) has its English
 * "other" form and its "one" form (English: n == 1), as stock's plurals resource.
 */
struct Text { const char *id; const char *english; const char *englishOne = nullptr; };
const Text TEXTS[] = {
    // the Material 3 pickers (androidx.wear.compose.material3, in every stock app that has one)
    //% "Hour"
    { QT_TRID_NOOP("id-ctl-time-picker-hour"), "Hour" }, // wear_m3c_time_picker_hour
    //% "Minute"
    { QT_TRID_NOOP("id-ctl-time-picker-minute"), "Minute" }, // wear_m3c_time_picker_minute
    //% "Second"
    { QT_TRID_NOOP("id-ctl-time-picker-second"), "Second" }, // wear_m3c_time_picker_second
    //% "Period"
    { QT_TRID_NOOP("id-ctl-time-picker-period"), "Period" }, // wear_m3c_time_picker_period
    // R13: a time picker's column as stock's Material 3 TimePicker says it (TimePicker createDescription: once a
    // column is selected, each column's content description is its value with its plural, "7 Hours")
    //% "%n Hours"
    { QT_TRID_N_NOOP("id-ctl-time-picker-hours-value"), "%n Hours", "%n Hour" }, // wear_m3c_time_picker_hours_content_description
    //% "%n Minutes"
    { QT_TRID_N_NOOP("id-ctl-time-picker-minutes-value"), "%n Minutes", "%n Minute" }, // wear_m3c_time_picker_minutes_content_description
    //% "%n Seconds"
    { QT_TRID_N_NOOP("id-ctl-time-picker-seconds-value"), "%n Seconds", "%n Second" }, // wear_m3c_time_picker_seconds_content_description
    //% "Day"
    { QT_TRID_NOOP("id-ctl-date-picker-day"), "Day" }, // wear_m3c_date_picker_day
    //% "Month"
    { QT_TRID_NOOP("id-ctl-date-picker-month"), "Month" }, // wear_m3c_date_picker_month
    //% "Year"
    { QT_TRID_NOOP("id-ctl-date-picker-year"), "Year" }, // wear_m3c_date_picker_year
    // R15: the heading while no column is selected (the screen reader on: stock's TimePicker and DatePicker start so)
    //% "Scroll to set time"
    { QT_TRID_NOOP("id-ctl-time-picker-heading"), "Scroll to set time" }, // wear_m3c_time_picker_heading
    //% "Scroll to set date"
    { QT_TRID_NOOP("id-ctl-date-picker-heading"), "Scroll to set date" }, // wear_m3c_date_picker_heading
    //% "Next"
    { QT_TRID_NOOP("id-ctl-picker-next"), "Next" }, // wear_m3c_picker_next_button_content_description
    //% "Confirm"
    { QT_TRID_NOOP("id-ctl-picker-confirm"), "Confirm" }, // wear_m3c_picker_confirm_button_content_description
    // R12: the picker's click label (TalkBack: "Double-tap to Select the value"; the column that has the focus
    // selects, another one is made the one to adjust) and the slider's decrease / increase segments
    //% "Select the value"
    { QT_TRID_NOOP("id-ctl-picker-hint-select"), "Select the value" }, // wear_m3c_picker_click_to_select_hint
    //% "Adjust the value"
    { QT_TRID_NOOP("id-ctl-picker-hint-adjust"), "Adjust the value" }, // wear_m3c_picker_click_to_adjust_hint
    //% "Decrease"
    { QT_TRID_NOOP("id-ctl-slider-decrease"), "Decrease" }, // wear_m3c_slider_decrease_content_description
    //% "Increase"
    { QT_TRID_NOOP("id-ctl-slider-increase"), "Increase" }, // wear_m3c_slider_increase_content_description
    // the alert dialogs and the confirmations
    //% "Confirm"
    { QT_TRID_NOOP("id-ctl-dialog-confirm"), "Confirm" }, // wear_m3c_alert_dialog_content_description_confirm_button
    //% "Dismiss"
    { QT_TRID_NOOP("id-ctl-dialog-dismiss"), "Dismiss" }, // wear_m3c_alert_dialog_content_description_dismiss_button
    //% "OK"
    { QT_TRID_NOOP("id-ctl-dialog-ok"), "OK" }, // android ok (the info popup's one button)
    //% "Check your phone"
    { QT_TRID_NOOP("id-ctl-open-on-phone"), "Check your phone" }, // wear_m3c_open_on_phone
    // the swipe-to-reveal action (the notification stream's)
    //% "Clear"
    { QT_TRID_NOOP("id-ctl-swipe-clear"), "Clear" }, // SysUI notification_clear
    // the emoji page (Gboard)
    //% "Recents"
    { QT_TRID_NOOP("id-ctl-emoji-recents"), "Recents" }, // emoji_recent_content_desc
    //% "Smileys and Emotions"
    { QT_TRID_NOOP("id-ctl-emoji-emotions"), "Smileys and Emotions" }, // emoji_category_emotions_content_desc
    //% "People"
    { QT_TRID_NOOP("id-ctl-emoji-people"), "People" }, // emoji_category_people_content_desc
    //% "Animals and nature"
    { QT_TRID_NOOP("id-ctl-emoji-animals-nature"), "Animals and nature" }, // emoji_category_animals_nature_content_desc
    //% "Food and drink"
    { QT_TRID_NOOP("id-ctl-emoji-food-drink"), "Food and drink" }, // emoji_category_food_drink_content_desc
    //% "Travel and places"
    { QT_TRID_NOOP("id-ctl-emoji-travel-places"), "Travel and places" }, // emoji_category_travel_places_content_desc
    //% "Activities and events"
    { QT_TRID_NOOP("id-ctl-emoji-activity"), "Activities and events" }, // emoji_category_activity_content_desc
    //% "Objects"
    { QT_TRID_NOOP("id-ctl-emoji-objects"), "Objects" }, // emoji_category_objects_content_desc
    //% "Symbols"
    { QT_TRID_NOOP("id-ctl-emoji-symbols"), "Symbols" }, // emoji_category_symbols_content_desc
    //% "Flags"
    { QT_TRID_NOOP("id-ctl-emoji-flags"), "Flags" }, // emoji_category_flags_content_desc
    //% "You haven't used any emojis yet"
    { QT_TRID_NOOP("id-ctl-emoji-empty-recent"), "You haven't used any emojis yet" }, // emoji_empty_recent_category
    //% "No emojis available"
    { QT_TRID_NOOP("id-ctl-emoji-empty"), "No emojis available" }, // emoji_empty_non_recent_category
    //% "Dismiss alternative Emojis"
    { QT_TRID_NOOP("id-ctl-emoji-close-variants"), "Dismiss alternative Emojis" }, // emoji_picker_fullscreen_popup_close_button_content_desc
    // voice input (Gboard's voice IME)
    //% "Initializing…"
    { QT_TRID_NOOP("id-ctl-voice-initializing"), "Initializing…" }, // voice_ime_initializing_text
    //% "Speak now"
    { QT_TRID_NOOP("id-ctl-voice-speak-now"), "Speak now" }, // voice_ime_speak_now_text
    //% "Listening…"
    { QT_TRID_NOOP("id-ctl-voice-listening"), "Listening…" }, // voice_ime_listening_text
    //% "Didn’t catch that. Try speaking again"
    { QT_TRID_NOOP("id-ctl-voice-restart-text"), "Didn’t catch that. Try speaking again" }, // voice_ime_restart_text
    //% "Voice input is unavailable, please use keyboard to input text instead."
    { QT_TRID_NOOP("id-ctl-voice-unavailable"), "Voice input is unavailable, please use keyboard to input text instead." }, // voice_input_unavailable_title
    //% "Cannot record audio while in a call"
    { QT_TRID_NOOP("id-ctl-voice-in-call"), "Cannot record audio while in a call" }, // audio_unavailable_error_title
    // R21 (p-voice WO-9): the microphone failed (Gboard cje.java:270-280: RECOGNITION_AUDIO_ERROR)
    //% "Oh no! There seems to be a issue with microphone. Continue with text reply instead."
    { QT_TRID_NOOP("id-ctl-voice-mic-error"), "Oh no! There seems to be a issue with microphone. Continue with text reply instead." }, // audio_input_error_title
    // R21 (p-voice WO-2): voice typing does not take the keyboard's language (Gboard xe.java:102-104)
    //% "Voice input not supported for %1"
    { QT_TRID_NOOP("id-ctl-voice-language"), "Voice input not supported for %1" }, // voice_input_unavailable_for_language_title
    //% "Stop voice dictation"
    { QT_TRID_NOOP("id-ctl-voice-stop"), "Stop voice dictation" }, // voiceime_stop_circle_desc
    //% "Restart voice dictation"
    { QT_TRID_NOOP("id-ctl-voice-restart"), "Restart voice dictation" }, // voiceime_stop_circle_restart_desc
    //% "Clear and restart voice dictation"
    { QT_TRID_NOOP("id-ctl-voice-clear-restart"), "Clear and restart voice dictation" }, // voiceime_step_back_icon_clear_and_restart_desc
    //% "Back to previous stage"
    { QT_TRID_NOOP("id-ctl-voice-back-stage"), "Back to previous stage" }, // voiceime_step_back_icon_back_stage_desc
    //% "Return to keyboard"
    { QT_TRID_NOOP("id-ctl-voice-keyboard"), "Return to keyboard" }, // voiceime_switch_to_prime_icon_desc
    //% "Voice input result is %1"
    { QT_TRID_NOOP("id-ctl-voice-result"), "Voice input result is %1" }, // voice_input_result_desc
    //% "Didn’t catch the results. Try speaking again"
    { QT_TRID_NOOP("id-ctl-voice-no-result"), "Didn’t catch the results. Try speaking again" }, // voice_input_no_result_desc
    // the Color theme names (Theme.colorPresets; SysUI's colorways)
    //% "Moonstone"
    { QT_TRID_NOOP("id-ctl-colorway-moonstone"), "Moonstone" }, // moonstone_colorway
    //% "Ivy"
    { QT_TRID_NOOP("id-ctl-colorway-ivy"), "Ivy" }, // ivy_colorway
    //% "Porcelain"
    { QT_TRID_NOOP("id-ctl-colorway-porcelain"), "Porcelain" }, // porcelain_colorway
    //% "Iris"
    { QT_TRID_NOOP("id-ctl-colorway-iris"), "Iris" }, // iris_colorway
    //% "Lemongrass"
    { QT_TRID_NOOP("id-ctl-colorway-lemongrass"), "Lemongrass" }, // lemongrass_colorway
    //% "Jade"
    { QT_TRID_NOOP("id-ctl-colorway-jade"), "Jade" }, // jade_colorway
    //% "Indigo"
    { QT_TRID_NOOP("id-ctl-colorway-indigo"), "Indigo" }, // indigo_colorway
    //% "Peony"
    { QT_TRID_NOOP("id-ctl-colorway-peony"), "Peony" }, // peony_colorway
};

const char PREFIX[] = "id-ctl-";

// the catalogues (build_translations installs them; tests/run-qemu.sh points a copy of the plugin at a
// folder of its own of the same length)
const char CATALOGUE_DIR[] = "/usr/share/translations/";
const char CATALOGUE[] = "qml-asteroid";

QString &directory()
{
    static QString dir = QString::fromLatin1(CATALOGUE_DIR);
    return dir;
}

// the English of the control texts, as a translator: it answers the ids of TEXTS only (qtTrId asks with no
// context), so every other lookup of the program goes on to its own catalogues
class EnglishTexts : public QTranslator
{
public:
    using QTranslator::QTranslator;
    QString translate(const char *context, const char *sourceText, const char *disambiguation = nullptr,
                      int n = -1) const override
    {
        Q_UNUSED(disambiguation)
        if ((context && *context) || !sourceText)
            return QString();
        return ControlTexts::english(sourceText, n);
    }
    bool isEmpty() const override { return false; }
};

} // namespace

QString ControlTexts::english(const char *id, int n)
{
    if (!id || std::strncmp(id, PREFIX, sizeof(PREFIX) - 1) != 0)
        return QString();
    for (const Text &t : TEXTS) {
        if (std::strcmp(id, t.id) == 0)
            return QString::fromUtf8(t.englishOne && n == 1 ? t.englishOne : t.english);
    }
    return QString();
}

void ControlTexts::setDirectory(const QString &dir)
{
    directory() = dir.endsWith(QLatin1Char('/')) ? dir : dir + QLatin1Char('/');
}

ControlTexts *ControlTexts::instance()
{
    static ControlTexts *s = nullptr;
    if (!s && QCoreApplication::instance())
        s = new ControlTexts(QCoreApplication::instance());
    return s;
}

void ControlTexts::install()
{
    instance();
}

ControlTexts *ControlTexts::create(QQmlEngine *qmlEngine, QJSEngine *jsEngine)
{
    Q_UNUSED(jsEngine)
    ControlTexts *c = instance();
    if (c && qmlEngine && !c->m_engines.contains(qmlEngine))
        c->m_engines.append(qmlEngine);
    QJSEngine::setObjectOwnership(c, QJSEngine::CppOwnership);
    return c;
}

ControlTexts::ControlTexts(QObject *parent) : QObject(parent)
{
    QCoreApplication *app = QCoreApplication::instance();
    // the English first: Qt asks the translators installed last first, so a catalogue wins where it has the id
    m_english = new EnglishTexts(this);
    app->installTranslator(m_english);
    m_followed = QLocale().name();
    load(m_followed);
    app->installEventFilter(this);
}

bool ControlTexts::load(const QString &locale)
{
    QCoreApplication *app = QCoreApplication::instance();
    // m_followed is set before: the LanguageChange events these calls send change nothing here
    if (m_catalogue) {
        QTranslator *old = m_catalogue;
        m_catalogue = nullptr;
        app->removeTranslator(old);
        delete old;
    }
    const QLocale l(locale);
    auto *t = new QTranslator(this);
    QString language;
    if (EosCatalogues::load(t, QString::fromLatin1(CATALOGUE), directory(), l)) {
        m_catalogue = t;
        app->installTranslator(t);
        language = l.name();
    } else {
        delete t;
    }
    if (language != m_language) {
        m_language = language;
        emit languageChanged();
    }
    return !language.isEmpty();
}

bool ControlTexts::useLanguage(const QString &locale)
{
    const bool found = load(locale.isEmpty() ? QLocale().name() : locale);
    for (const QPointer<QQmlEngine> &e : std::as_const(m_engines)) {
        if (e)
            e->retranslate();
    }
    return found;
}

bool ControlTexts::eventFilter(QObject *watched, QEvent *event)
{
    if (event->type() == QEvent::LanguageChange && watched == QCoreApplication::instance()) {
        const QString now = QLocale().name();
        if (now != m_followed) {
            m_followed = now;
            load(now);
        }
    }
    return false;
}
