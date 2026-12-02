/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: LGPL-2.1-or-later
 */

#include "zoneinfo.h"

#include <QDBusConnection>
#include <QFile>
#include <QLocale>
#include <QTimeZone>

static const char TimedatePath[] = "/org/freedesktop/timedate1";
static const char TimedateInterface[] = "org.freedesktop.timedate1";

ZoneInfo::ZoneInfo(QObject *parent)
    : QObject(parent)
    , m_tabFile(QStringLiteral("/usr/share/zoneinfo/zone.tab"))
{
}

QObject *ZoneInfo::qmlInstance(QQmlEngine *engine, QJSEngine *scriptEngine)
{
    Q_UNUSED(engine);
    Q_UNUSED(scriptEngine);
    return new ZoneInfo;
}

QString ZoneInfo::systemZone()
{
    return QString::fromLatin1(QTimeZone::systemTimeZoneId());
}

QString ZoneInfo::zone() const
{
    if (!m_zoneRead) {
        m_zone = systemZone();
        m_zoneRead = true;
        watch();
    }
    return m_zone;
}

// the zone changes through timedated (Settings, the phone's time sync, setup); its PropertiesChanged on the
// system bus carries the new Timezone. No sender name is given, so QtDBus does not follow the bus-activated
// timedated's name owner (which would wake us each time it starts and exits).
void ZoneInfo::watch() const
{
    if (m_watching)
        return;
    m_watching = true;
    QDBusConnection bus = QDBusConnection::systemBus();
    if (!bus.isConnected())
        return;
    bus.connect(QString(), QLatin1String(TimedatePath), QStringLiteral("org.freedesktop.DBus.Properties"),
                QStringLiteral("PropertiesChanged"), const_cast<ZoneInfo *>(this),
                SLOT(timedateChanged(QString, QVariantMap, QStringList)));
}

void ZoneInfo::timedateChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated)
{
    if (interface != QLatin1String(TimedateInterface))
        return;
    const QString key = QStringLiteral("Timezone");
    if (!changed.contains(key) && !invalidated.contains(key))
        return;
    QString now = changed.value(key).toString();
    if (now.isEmpty() || !QTimeZone::isTimeZoneIdAvailable(now.toLatin1()))
        now = systemZone();
    if (now == m_zone)
        return;
    m_zone = now;
    m_zoneRead = true;
    emit zoneChanged();
}

void ZoneInfo::setTabFile(const QString &file)
{
    if (file == m_tabFile)
        return;
    m_tabFile = file;
    m_loaded = false;
    m_countries.clear();
    emit tabFileChanged();
}

void ZoneInfo::load() const
{
    if (m_loaded)
        return;
    m_loaded = true;
    m_countries.clear();
    QFile file(m_tabFile);
    if (!file.open(QIODevice::ReadOnly))
        return;
    const QList<QByteArray> lines = file.readAll().split('\n');
    for (const QByteArray &raw : lines) {
        if (raw.isEmpty() || raw.startsWith('#'))
            continue;
        // country code(s), coordinates, zone id, comments (tab separated)
        const QList<QByteArray> f = raw.split('\t');
        if (f.size() < 3)
            continue;
        const QString id = QString::fromLatin1(f.at(2)).trimmed();
        const QString first = QString::fromLatin1(f.at(0)).trimmed().section(QLatin1Char(','), 0, 0).toUpper();
        if (!id.isEmpty() && first.size() == 2 && !m_countries.contains(id))
            m_countries.insert(id, first);
    }
}

QString ZoneInfo::country(const QString &zoneId) const
{
    const QString id = zoneId.trimmed();
    if (id.isEmpty())
        return QString();
    load();
    const QString listed = m_countries.value(id);
    if (!listed.isEmpty())
        return listed;
    // not in the tab (a backward link such as "US/Eastern"): Qt's zone data, if it knows one
    const QByteArray raw = id.toLatin1();
    if (!QTimeZone::isTimeZoneIdAvailable(raw))
        return QString();
    const QLocale::Territory t = QTimeZone(raw).territory();
    const QString code = t == QLocale::AnyTerritory ? QString() : QLocale::territoryToCode(t);
    return code.size() == 2 ? code.toUpper() : QString();
}
