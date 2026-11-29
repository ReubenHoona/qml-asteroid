/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

#ifndef WORDPREDICTOR_H
#define WORDPREDICTOR_H

#include <QObject>
#include <QQmlParserStatus>
#include <QStringList>
#include <QtQml/qqmlregistration.h>

struct WordPredictorList;

/*
 * WordPredictor: the suggestions of WearKeyboard, as Gboard's strip shows
 * them: completions of the word being typed and, when it is no word,
 * corrections of it (one or two letters off), the likeliest first and in
 * the case it was typed in.
 *
 * The words of a language come from /usr/share/asteroid-keyboard/
 * <language>_<REGION>.words, else <language>.words ("word<TAB>rank", rank
 * the commonness, 10 for the commonest; the image's asteroid-keyboard-words:
 * SCOWL's British English en_GB.words, the default, and American English
 * en_US.words). A list is read once per process, in a worker thread, when
 * the first WordPredictor of its language is complete; until then (or
 * without the file: a language with no list) available is false and
 * suggest() returns nothing. The commonest-words order and the contractions
 * typed without their apostrophe are English's only. ASTEROID_KEYBOARD_WORDS
 * names another English list (tests), source a list to read instead.
 * A suggestion takes well under a millisecond for a completion and a few
 * for a correction on the watch.
 */
class WordPredictor : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    QML_ELEMENT
    Q_INTERFACES(QQmlParserStatus)
    Q_PROPERTY(bool available READ available NOTIFY availableChanged)
    /* The keyboard language (BCP 47, "en-GB", "de-DE"); "" English (UK) */
    Q_PROPERTY(QString language READ language WRITE setLanguage NOTIFY languageChanged)
    /* For tests: the list to read (a path or file:// URL) instead of the language's */
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY sourceChanged)

public:
    explicit WordPredictor(QObject *parent = nullptr);

    bool available() const;
    QString language() const;
    void setLanguage(const QString &language);
    QString source() const;
    void setSource(const QString &source);

    void classBegin() override;
    void componentComplete() override;

    /* Up to count words for the word being typed, the likeliest first */
    Q_INVOKABLE QStringList suggest(const QString &word, int count = 3) const;
    /* The word is in the list (any case) */
    Q_INVOKABLE bool isWord(const QString &word) const;
    /*
     * The words a glide (gesture) can mean, for the decoder in
     * keyboard/prediction/GlideDecoder.js: the words of minLetters to
     * maxLetters letters (a-z, apostrophes ignored) that begin with one of
     * the letters of firsts and end with one of lasts, the likeliest first
     * (the order of suggest()), at most limit. Names keep their capitals.
     */
    Q_INVOKABLE QStringList glideCandidates(const QString &firsts, const QString &lasts,
                                            int minLetters = 2, int maxLetters = 24, int limit = 3000) const;

    /* For tests: read this list instead (before the first WordPredictor) */
    static void setWordsFile(const QString &path);

signals:
    void availableChanged();
    void languageChanged();
    void sourceChanged();

private:
    QString path() const;
    void attach();

    QString m_language;
    QString m_source;
    bool m_english = true;
    bool m_complete = false;
    WordPredictorList *m_list = nullptr;
};

#endif // WORDPREDICTOR_H
