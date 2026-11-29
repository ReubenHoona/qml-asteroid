/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

#include "keyboardnames.h"

#include <QLocale>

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
