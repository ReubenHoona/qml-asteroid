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

private:
    mutable QHash<QString, QString> m_cache;
};

#endif // KEYBOARDNAMES_H
