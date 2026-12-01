/*
 * Copyright (C) 2026 eos-mainline contributors
 * SPDX-License-Identifier: BSD-3-Clause
 *
 * R11 K-05: ControlTexts (the controls' own texts) follows the program's language: when the program sets the
 * default QLocale and installs its catalogues again (AsteroidApp's LocaleFollower, the launcher's LocaleManager),
 * the catalogue qml-asteroid of the new language answers the controls' ids; the English built in answers the
 * rest, and nothing else of the program is answered by the controls. On an invented catalogue
 * (tests/controltexts/i18n, made into TST_I18N_DIR by xbuild-ctests.sh).
 */

#include <QtTest>
#include <QCoreApplication>
#include <QLocale>
#include <QTranslator>

#include "controltexts.h"

#ifndef TST_I18N_DIR
#define TST_I18N_DIR "i18n"
#endif

// a program's own catalogue: installing it sends the LanguageChange a program's language change sends
class ProgramCatalogue : public QTranslator
{
public:
    QString translate(const char *, const char *, const char * = nullptr, int = -1) const override { return QString(); }
    bool isEmpty() const override { return false; }
};

class TstControlTexts : public QObject
{
    Q_OBJECT

    static QString hour() { return qtTrId("id-ctl-time-picker-hour"); }
    static ControlTexts *ct() { return ControlTexts::instance(); }
    ProgramCatalogue program;

    // what LocaleFollower::apply does: the default locale, then the program's catalogues again
    void programLanguage(const char *locale)
    {
        QLocale::setDefault(QLocale(QString::fromLatin1(locale)));
        QCoreApplication::removeTranslator(&program);
        QCoreApplication::installTranslator(&program);
    }

private slots:
    void initTestCase()
    {
        QLocale::setDefault(QLocale(QStringLiteral("en_US")));
        ControlTexts::setDirectory(QStringLiteral(TST_I18N_DIR));
        QVERIFY2(QFile::exists(QStringLiteral(TST_I18N_DIR "/qml-asteroid.de_DE.qm")), TST_I18N_DIR);
        ControlTexts::install();
        QVERIFY(ct() != nullptr);
        QCoreApplication::installTranslator(&program);
    }

    void english()
    {
        QCOMPARE(ct()->language(), QString());
        QCOMPARE(hour(), QStringLiteral("Hour"));
        QCOMPARE(qtTrId("id-ctl-voice-result").arg(QStringLiteral("hi")), QStringLiteral("Voice input result is hi"));
        QCOMPARE(qtTrId("id-ctl-voice-restart-text"), QStringLiteral("Didn’t catch that. Try speaking again"));
        QCOMPARE(ControlTexts::english("id-ctl-colorway-peony"), QStringLiteral("Peony"));
        // R13: a plural's English forms (stock's wear_m3c_time_picker_hours_content_description)
        QCOMPARE(ControlTexts::english("id-ctl-time-picker-hours-value", 1), QStringLiteral("%n Hour"));
        QCOMPARE(ControlTexts::english("id-ctl-time-picker-hours-value", 7), QStringLiteral("%n Hours"));
        QCOMPARE(qtTrId("id-ctl-time-picker-hours-value", 7), QStringLiteral("7 Hours"));
        QCOMPARE(qtTrId("id-ctl-time-picker-minutes-value", 1), QStringLiteral("1 Minute"));
        // not a control text: the controls do not answer
        QVERIFY(ControlTexts::english("id-ctl-no-such-text").isNull());
        QVERIFY(ControlTexts::english("id-kbd-change-language").isNull());
        QCOMPARE(qtTrId("id-tst-other"), QStringLiteral("id-tst-other"));
        QCOMPARE(QCoreApplication::translate("Ctx", "id-ctl-time-picker-hour"), QStringLiteral("id-ctl-time-picker-hour"));
    }

    void followsTheProgram()
    {
        QSignalSpy changed(ct(), &ControlTexts::languageChanged);
        programLanguage("de_DE");
        QCOMPARE(ct()->language(), QStringLiteral("de_DE"));
        QCOMPARE(hour(), QStringLiteral("Stunde"));
        QCOMPARE(changed.count(), 1);
        // an id the catalogue lacks: the English built in
        QCOMPARE(qtTrId("id-ctl-date-picker-day"), QStringLiteral("Day"));
        // another LanguageChange in the same language: nothing loaded again
        programLanguage("de_DE");
        QCOMPARE(changed.count(), 1);
        // a region without a catalogue of its own: the language's (eoscatalogues.h)
        programLanguage("de_AT");
        QCOMPARE(hour(), QStringLiteral("Stunde"));
        // back to English: the English built in
        programLanguage("en_US");
        QCOMPARE(ct()->language(), QString());
        QCOMPARE(hour(), QStringLiteral("Hour"));
        QCOMPARE(changed.count(), 3);
    }

    void useLanguage()
    {
        // a test's choice stays until the program's language changes
        QVERIFY(ct()->useLanguage(QStringLiteral("de_DE")));
        QCOMPARE(hour(), QStringLiteral("Stunde"));
        programLanguage("en_US");
        QCOMPARE(hour(), QStringLiteral("Stunde"));
        programLanguage("fr_FR");
        QCOMPARE(ct()->language(), QString());
        QCOMPARE(hour(), QStringLiteral("Hour"));
        QVERIFY(!ct()->useLanguage(QString()));
        QCOMPARE(hour(), QStringLiteral("Hour"));
    }
};

QTEST_GUILESS_MAIN(TstControlTexts)
#include "tst_controltexts.moc"
