/*
 * Copyright (C) 2026 eos-mainline contributors
 * SPDX-License-Identifier: BSD-3-Clause
 */

#ifndef CONTROLTEXTS_H
#define CONTROLTEXTS_H

#include <QList>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QQmlEngine;
class QJSEngine;
class QTranslator;

/*
 * ControlTexts: the controls' own texts in the program's language (R11 K-05): the pickers' column names
 * and buttons, the alert dialogs' buttons, the open-on-phone confirmation, the swipe-to-reveal action, the
 * emoji page, voice input and the Color theme names. Before, they were qsTr() texts no catalogue had, so
 * they were English in every language.
 *
 * The controls' QML asks for them with qsTrId("id-ctl-..."), as a program asks for its own texts, and this
 * class makes those ids resolve in every program that imports org.asteroid.controls, with no change to the
 * program (the controls plugin installs it as the first engine starts):
 *  - the English built in (TEXTS in controltexts.cpp: the //% texts lupdate reads, stock's English), as a
 *    translator of its own installed first, so an id never shows raw (a harness without catalogues);
 *  - the catalogue of the program's language, /usr/share/translations/qml-asteroid.<locale>.qm (stock's own
 *    translations, i18n/qml-asteroid.*.ts, the catalogue R10 made for the keyboard), chosen as every
 *    program of the image chooses (eoscatalogues.h: en_NZ reads en_GB's, de_AT de_DE's), installed after it;
 *  - a new language: the program sets the default QLocale and installs its own catalogues again
 *    (AsteroidApp's LocaleFollower, the launcher's LocaleManager), and QCoreApplication sends a
 *    LanguageChange for that; the first one that comes with another QLocale() takes the catalogue of the
 *    new language, before the program calls retranslate() (an application event filter that looks at
 *    nothing but LanguageChange events of the application).
 * The ids start with "id-ctl-", so no program's catalogue has them. The keyboard keeps its own lookup
 * (KeyboardNames.text(), the system language).
 */
class ControlTexts : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ControlTexts)
    QML_SINGLETON
    /* the language whose catalogue is installed ("de_DE"); "" none (the English built in shows) */
    Q_PROPERTY(QString language READ language NOTIFY languageChanged)

public:
    static ControlTexts *instance();
    /* the English and the catalogue of QLocale() into the application, once (the plugin's initializeEngine) */
    static void install();
    static ControlTexts *create(QQmlEngine *qmlEngine, QJSEngine *jsEngine);

    /* the English built in for a control text id (a plural's form for n: English "one" is n == 1); a null string
       for any other id */
    static QString english(const char *id, int n = -1);
    /* the folder of the catalogues (tests; the image's is /usr/share/translations/) */
    static void setDirectory(const QString &directory);

    QString language() const { return m_language; }

    /* The catalogue of locale ("de_DE"; "" the program's, QLocale()) instead of the one followed, and the
       bindings of the engines that use the controls evaluated again (a test; the program's language change
       needs none of this). True when that language has a catalogue. */
    Q_INVOKABLE bool useLanguage(const QString &locale);

signals:
    void languageChanged();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    explicit ControlTexts(QObject *parent);
    bool load(const QString &locale);

    QTranslator *m_english = nullptr;
    QTranslator *m_catalogue = nullptr;
    QString m_language;
    // QLocale().name() when it was last followed
    QString m_followed;
    QList<QPointer<QQmlEngine>> m_engines;
};

#endif // CONTROLTEXTS_H
