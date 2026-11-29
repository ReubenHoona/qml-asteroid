/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

#ifndef KEYBOARDNAMES_H
#define KEYBOARDNAMES_H

#include <QHash>
#include <QObject>
#include <QString>
#include <QtQml/qqmlregistration.h>

class QTranslator;

/*
 * KeyboardNames: the names of the keyboard languages in the language of
 * the user interface, as stock Gboard for Wear OS shows them in its
 * language list, its switcher and the Languages row (LanguageTag.k(),
 * defpackage/gcm.java:94-104 and 360-400): ICU's display name of the tag
 * in the system language (Android's Locale.getDisplayName), its first
 * letter in upper case, except for the tags of stock's
 * language_tag_display_name_map (values/arrays.xml), which name the
 * region shortly ("English (UK)", "English (US)", "Spanish (US)"), leave
 * it out ("Belarusian", "Thai", "Hebrew") or name the script ("Serbian
 * (Cyrillic)", "Uzbek (Latin)", "Malay (Latin, Malaysia)").
 *
 * The tags of that map the keyboard offers take Gboard's own string in the
 * UI language (gcm.j(): subtype_locale_* in values-<language>, as it is;
 * values/ English where Gboard has none), from the catalogue qml-asteroid
 * (/usr/share/translations/qml-asteroid.<locale>.qm, stock's translations;
 * the ICU name above only when no catalogue is installed). text() gives
 * the keyboard's own texts (the switcher's "Change Language", "Language
 * settings", the language list's title and toast...) the same way.
 */
class KeyboardNames : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

public:
    explicit KeyboardNames(QObject *parent = nullptr);

    /* The name of the keyboard language tag ("en-GB", Gboard's tags: "iw", "in") in the language
       uiLocale ("de_DE"; "" the application's, QLocale()) */
    Q_INVOKABLE QString displayName(const QString &tag, const QString &uiLocale = QString()) const;
    /* The keyboard's text id ("id-kbd-change-language": the ids of keyboardnames.cpp's TEXTS) in the language
       uiLocale ("" the application's): Gboard's string from the catalogue of that language, else the English
       catalogue's, else the English built in (no catalogue installed) */
    Q_INVOKABLE QString text(const QString &id, const QString &uiLocale = QString()) const;

private:
    // the catalogue qml-asteroid of a UI language ("en": the English one), as every program of the image
    // chooses it (eoscatalogues.h); null when there is none
    QTranslator *catalogue(const QString &ui) const;
    // the text of id in the catalogue of ui, else in the English one; "" in neither
    QString lookup(const char *id, const QString &ui) const;
    mutable QHash<QString, QString> m_cache;
    mutable QHash<QString, QTranslator *> m_catalogues;
};

#endif // KEYBOARDNAMES_H
