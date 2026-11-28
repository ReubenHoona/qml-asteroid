/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 *
 * R5 C-03: AsteroidApp's catalogues (installTranslators) and the language follower (LocaleFollower), on
 * invented catalogues (the .ts files of tests/asteroidapp/i18n, made into TST_I18N_DIR by xbuild-ctests.sh): a new
 * language replaces the app's catalogues, and a running app's QML text follows the Locale localed
 * announces, as the launcher does. No bus is needed: localed's signal is handed to the slot.
 */

#include <QtTest>
#include <QDBusConnection>
#include <QDBusVariant>
#include <QFile>
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QThread>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickView>

#include "asteroidapp.h"
#include "eoscatalogues.h"
#include "localefollower.h"

#ifndef TST_I18N_DIR
#define TST_I18N_DIR "i18n"
#endif

// a stand-in for systemd-localed on the test's system bus: its Locale property, which QtDBus serves through
// org.freedesktop.DBus.Properties.Get (in a thread of its own, so the test's blocking call is answered)
class FakeLocaled : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.locale1")
    Q_PROPERTY(QStringList Locale READ locale)

public:
    QStringList value;
    QStringList locale() const { return value; }
};

class TstAsteroidApp : public QObject
{
    Q_OBJECT

    QString dir() const { return QStringLiteral(TST_I18N_DIR); }
    static QString hello() { return qtTrId("id-tst-hello"); }
    static QString colour() { return qtTrId("id-tst-colour"); }

private slots:
    void initTestCase()
    {
        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        QVERIFY2(QFile::exists(dir() + QStringLiteral("/tst-app.en.qm")), qPrintable(dir()));
    }

    void langOf()
    {
        QCOMPARE(LocaleFollower::langOf({ QStringLiteral("LANG=fr_FR.utf8") }), QStringLiteral("fr_FR.utf8"));
        QCOMPARE(LocaleFollower::langOf({ QStringLiteral("LC_TIME=en_GB.utf8"), QStringLiteral("LANG=de_DE.utf8") }),
                 QStringLiteral("de_DE.utf8"));
        QCOMPARE(LocaleFollower::langOf({ QStringLiteral("LC_TIME=en_GB.utf8") }), QString());
        QCOMPARE(LocaleFollower::langOf({}), QString());
    }

    // a second call replaces the first one's catalogues (the old language's text does not stay)
    void installReplaces()
    {
        // en_GB: the English fallback, and en_GB's catalogue (it has only id-tst-colour: Hello is the fallback's)
        QCOMPARE(AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir()), 2);
        QCOMPARE(hello(), QStringLiteral("Hello"));
        QLocale::setDefault(QLocale(QStringLiteral("fr_FR")));
        QCOMPARE(AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir()), 2);
        QCOMPARE(hello(), QStringLiteral("Bonjour"));
        QCOMPARE(AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir()), 2);
        QCOMPARE(hello(), QStringLiteral("Bonjour"));
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        QCOMPARE(AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir()), 2);
        QCOMPARE(hello(), QStringLiteral("Hello"));
        // an id the language lacks falls back to English
        QLocale::setDefault(QLocale(QStringLiteral("fr_FR")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        QCOMPARE(qtTrId("id-tst-only-english"), QStringLiteral("Only English"));
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
    }

    // localed's Locale: the app's language, its catalogues and the QML of its window
    void followerApplies()
    {
        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        LocaleFollower follower(qApp, QStringLiteral("tst-app"), dir());
        QCOMPARE(follower.language(), QStringLiteral("en_GB.utf8"));
        QSignalSpy changed(&follower, &LocaleFollower::languageChanged);

        QQuickView view;
        QQmlComponent c(view.engine());
        c.setData("import QtQuick\nText { text: qsTrId(\"id-tst-hello\") }", QUrl());
        QScopedPointer<QObject> text(c.create());
        QVERIFY2(text, qPrintable(c.errorString()));
        QCOMPARE(text->property("text").toString(), QStringLiteral("Hello"));

        // the signal of another interface, or of another property, changes nothing
        follower.propertiesChanged(QStringLiteral("org.freedesktop.timedate1"),
                                   { { QStringLiteral("Locale"), QStringList{ QStringLiteral("LANG=fr_FR.utf8") } } }, {});
        follower.propertiesChanged(QStringLiteral("org.freedesktop.locale1"),
                                   { { QStringLiteral("X11Layout"), QStringLiteral("us") } }, {});
        QCOMPARE(changed.count(), 0);
        QCOMPARE(text->property("text").toString(), QStringLiteral("Hello"));

        // localed: LANG=fr_FR.utf8
        follower.propertiesChanged(QStringLiteral("org.freedesktop.locale1"),
                                   { { QStringLiteral("Locale"), QStringList{ QStringLiteral("LANG=fr_FR.utf8") } } }, {});
        QCOMPARE(changed.count(), 1);
        QCOMPARE(changed.at(0).at(0).toString(), QStringLiteral("fr_FR.utf8"));
        QCOMPARE(follower.language(), QStringLiteral("fr_FR.utf8"));
        QCOMPARE(qgetenv("LANG"), QByteArray("fr_FR.utf8"));
        QCOMPARE(QLocale().name(), QStringLiteral("fr_FR"));
        QCOMPARE(text->property("text").toString(), QStringLiteral("Bonjour"));

        // the same again: nothing to do
        QVERIFY(!follower.apply(QStringLiteral("fr_FR.utf8")));
        QVERIFY(!follower.apply(QString()));
        QCOMPARE(changed.count(), 1);

        // and back to English
        QVERIFY(follower.apply(QStringLiteral("en_GB.utf8")));
        QCOMPARE(text->property("text").toString(), QStringLiteral("Hello"));
        QCOMPARE(QLocale().name(), QStringLiteral("en_GB"));
    }

    // R5 C-04: the phone's language with a region the image has no catalogue for (de_AT): the language's own
    // catalogue (de_DE), the region's formats kept
    void nearestCatalogue()
    {
        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        LocaleFollower follower(qApp, QStringLiteral("tst-app"), dir());
        QVERIFY(follower.apply(QStringLiteral("de_AT.utf8")));
        QCOMPARE(QLocale().name(), QStringLiteral("de_AT"));
        QCOMPARE(hello(), QStringLiteral("Hallo"));
        QCOMPARE(qtTrId("id-tst-only-english"), QStringLiteral("Only English"));
        // a language without any catalogue: English
        QVERIFY(follower.apply(QStringLiteral("sw_KE.utf8")));
        QCOMPARE(hello(), QStringLiteral("Hello"));
        // a region of a language-only catalogue: QTranslator's own find (fr_CA: fr)
        QVERIFY(follower.apply(QStringLiteral("fr_CA.utf8")));
        QCOMPARE(hello(), QStringLiteral("Bonjour"));
        QVERIFY(follower.apply(QStringLiteral("en_GB.utf8")));
        QCOMPARE(hello(), QStringLiteral("Hello"));
    }

    // R6 K-05: an English region of CLDR's en_001 without a catalogue of its own (NZ, AU, IE, IN, 001) reads the
    // en_GB catalogue (British, as stock's values-en-rGB), not tst-app.en, which QTranslator's own search would take
    // first; the US and its territories (en_US, en_PR, en_US_POSIX) read the English of the code (tst-app.en)
    void englishRegions()
    {
        QVERIFY(EosCatalogues::britishEnglish(QLocale(QStringLiteral("en_NZ"))));
        QVERIFY(EosCatalogues::britishEnglish(QLocale(QStringLiteral("en_GB"))));
        QVERIFY(EosCatalogues::britishEnglish(QLocale(QStringLiteral("en_001"))));
        QVERIFY(!EosCatalogues::britishEnglish(QLocale(QStringLiteral("en_US"))));
        QVERIFY(!EosCatalogues::britishEnglish(QLocale(QStringLiteral("en_VI"))));
        QVERIFY(!EosCatalogues::britishEnglish(QLocale(QStringLiteral("en"))));
        QVERIFY(!EosCatalogues::britishEnglish(QLocale(QStringLiteral("de_AT"))));
        QCOMPARE(EosCatalogues::nearest(QStringLiteral("tst-app"), dir(), QLocale(QStringLiteral("en_AU"))), QString());

        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        QCOMPARE(colour(), QStringLiteral("Colour"));
        LocaleFollower follower(qApp, QStringLiteral("tst-app"), dir());
        for (const char *lang : { "en_NZ.utf8", "en_AU.utf8", "en_IE.utf8", "en_IN.utf8", "en_001.utf8" }) {
            QVERIFY2(follower.apply(QString::fromLatin1(lang)), lang);
            QVERIFY2(colour() == QStringLiteral("Colour"), lang);
            QCOMPARE(hello(), QStringLiteral("Hello"));
        }
        for (const char *lang : { "en_US.utf8", "en_PR.utf8", "en_US_POSIX" }) {
            QVERIFY2(follower.apply(QString::fromLatin1(lang)), lang);
            QVERIFY2(colour() == QStringLiteral("Color"), lang);
        }
        // the rule of the other languages stays: de_AT reads de_DE
        QVERIFY(follower.apply(QStringLiteral("de_AT.utf8")));
        QCOMPARE(hello(), QStringLiteral("Hallo"));
        QCOMPARE(colour(), QStringLiteral("Color"));
        QVERIFY(follower.apply(QStringLiteral("en_GB.utf8")));
        QCOMPARE(colour(), QStringLiteral("Colour"));
    }

    // R6 K-05, C-03: an app starts in the system's language now, not the LANG its booster (forked before a change)
    // or the user manager had; the file localed keeps when localed does not run
    void startLanguage()
    {
        QTemporaryDir tmp;
        const QString conf = tmp.filePath(QStringLiteral("locale.conf"));
        const QString missing = tmp.filePath(QStringLiteral("none"));
        const QDBusConnection noBus{ QString() };
        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        LocaleFollower follower(qApp, QStringLiteral("tst-app"), dir());

        // nothing names a language (no bus, no file): LANG stands, start-up goes on
        QCOMPARE(LocaleFollower::systemLanguage(noBus, missing), QString());
        QVERIFY(!follower.adoptSystemLanguage(noBus, missing));
        QCOMPARE(QLocale().name(), QStringLiteral("en_GB"));
        QCOMPARE(qgetenv("LANG"), QByteArray("en_GB.utf8"));

        // LANG says en_GB, the system fr_FR: the app comes up French
        QFile file(conf);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("LANG=\"fr_FR.utf8\"\n");
        file.close();
        QCOMPARE(LocaleFollower::systemLanguage(noBus, conf), QStringLiteral("fr_FR.utf8"));
        QVERIFY(follower.adoptSystemLanguage(noBus, conf));
        QCOMPARE(qgetenv("LANG"), QByteArray("fr_FR.utf8"));
        QCOMPARE(QLocale().name(), QStringLiteral("fr_FR"));
        QCOMPARE(follower.language(), QStringLiteral("fr_FR.utf8"));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        QCOMPARE(hello(), QStringLiteral("Bonjour"));
        // they agree: nothing changes
        QVERIFY(!follower.adoptSystemLanguage(noBus, conf));

        // a booster's process: LANG is the new one (the invoker's), the default locale still the booster's
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        QVERIFY(follower.adoptSystemLanguage(noBus, conf));
        QCOMPARE(QLocale().name(), QStringLiteral("fr_FR"));

        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
    }

    // localed's Locale when it runs (it wins over the file); not started when it does not (the file then)
    void startLanguageFromLocaled()
    {
        // only on a private bus (a stand-in localed owns its name there): never the machine's system bus
        if (qEnvironmentVariable("TST_PRIVATE_BUS") != QLatin1String("1"))
            QSKIP("no private bus (r6/k05/harness/cx.sh BUS=1 runs it in dbus-run-session with TST_PRIVATE_BUS=1)");
        QDBusConnection bus = QDBusConnection::systemBus();
        QVERIFY(bus.isConnected());
        QTemporaryDir tmp;
        const QString conf = tmp.filePath(QStringLiteral("locale.conf"));
        const QString missing = tmp.filePath(QStringLiteral("none"));
        QFile file(conf);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("LANG=de_DE.utf8\n");
        file.close();
        // no localed on the bus: not started, the file
        QCOMPARE(LocaleFollower::systemLanguage(bus, conf), QStringLiteral("de_DE.utf8"));
        QCOMPARE(LocaleFollower::systemLanguage(bus, missing), QString());

        QThread thread;
        FakeLocaled *fake = new FakeLocaled;
        fake->value = QStringList{ QStringLiteral("LANG=fr_FR.utf8"), QStringLiteral("LC_TIME=en_GB.utf8") };
        fake->moveToThread(&thread);
        thread.start();
        QDBusConnection server = QDBusConnection::connectToBus(QDBusConnection::SystemBus, QStringLiteral("fakelocaled"));
        QVERIFY(server.isConnected());
        QVERIFY(server.registerObject(QStringLiteral("/org/freedesktop/locale1"), fake, QDBusConnection::ExportAllProperties));
        QVERIFY(server.registerService(QStringLiteral("org.freedesktop.locale1")));

        QCOMPARE(LocaleFollower::systemLanguage(bus, conf), QStringLiteral("fr_FR.utf8"));
        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        LocaleFollower follower(qApp, QStringLiteral("tst-app"), dir());
        QVERIFY(follower.adoptSystemLanguage(bus, missing));
        QCOMPARE(QLocale().name(), QStringLiteral("fr_FR"));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        QCOMPARE(hello(), QStringLiteral("Bonjour"));
        QVERIFY(!follower.adoptSystemLanguage(bus, missing));

        server.unregisterService(QStringLiteral("org.freedesktop.locale1"));
        server.unregisterObject(QStringLiteral("/org/freedesktop/locale1"));
        QDBusConnection::disconnectFromBus(QStringLiteral("fakelocaled"));
        thread.quit();
        thread.wait();
        delete fake;
        qputenv("LANG", "en_GB.utf8");
        QLocale::setDefault(QLocale(QStringLiteral("en_GB")));
        AsteroidApp::installTranslators(qApp, QStringLiteral("tst-app"), dir());
        QCOMPARE(hello(), QStringLiteral("Hello"));
    }

    void noBus()
    {
        LocaleFollower follower(qApp, QStringLiteral("tst-app"), dir());
        QVERIFY(!follower.watch(QDBusConnection(QString())));
    }
};

QTEST_MAIN(TstAsteroidApp)
#include "tst_asteroidapp.moc"
