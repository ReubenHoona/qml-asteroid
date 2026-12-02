/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: LGPL-2.1-or-later
 */

#ifndef ZONEINFO_H
#define ZONEINFO_H

#include <QHash>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>

class QQmlEngine;
class QJSEngine;

/*
 * ZoneInfo: the watch's time zone and the country of a zone, for the rules that
 * follow the region (UnitSystem in org.asteroid.controls: miles or kilometres).
 *
 *   ZoneInfo.zone                    // "Europe/Berlin": the zone in force
 *   ZoneInfo.country("Europe/Berlin") // "DE"
 *   ZoneInfo.country("Etc/UTC")       // "": no country
 *
 * country(): the first code of the zone's line in the tz database's zone.tab
 * (zone1970.tab lists several, "CH,DE,LI": the first), else Qt's zone data for a
 * zone the tab does not list (a backward link such as "US/Eastern"), else "".
 * zone: QTimeZone::systemTimeZoneId() (TZ, else /etc/localtime, which timedated
 * sets). It is read again when timedated says the zone changed (the
 * PropertiesChanged signal of org.freedesktop.timedate1 on the system bus), so a
 * binding that reads it follows the change. No timer, no polling: the tab is
 * read once, at the first country() call.
 */
class ZoneInfo : public QObject
{
    Q_OBJECT
    Q_DISABLE_COPY(ZoneInfo)
    Q_PROPERTY(QString zone READ zone NOTIFY zoneChanged)
    Q_PROPERTY(QString tabFile READ tabFile WRITE setTabFile NOTIFY tabFileChanged)
public:
    explicit ZoneInfo(QObject *parent = nullptr);
    static QObject *qmlInstance(QQmlEngine *engine, QJSEngine *scriptEngine);

    QString zone() const;
    QString tabFile() const { return m_tabFile; }
    void setTabFile(const QString &file);

    /* the ISO 3166 alpha-2 code of a zone, "" when it has none */
    Q_INVOKABLE QString country(const QString &zoneId) const;
    /* the country of the zone in force */
    Q_INVOKABLE QString systemCountry() const { return country(zone()); }

signals:
    void zoneChanged();
    void tabFileChanged();

private slots:
    void timedateChanged(const QString &interface, const QVariantMap &changed, const QStringList &invalidated);

private:
    void watch() const;
    void load() const;
    static QString systemZone();

    QString m_tabFile;
    mutable QString m_zone;
    mutable bool m_zoneRead = false;
    mutable bool m_watching = false;
    mutable bool m_loaded = false;
    mutable QHash<QString, QString> m_countries;
};

#endif // ZONEINFO_H
