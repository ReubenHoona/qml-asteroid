/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

pragma Singleton

import QtQuick
import Nemo.Configuration
import org.asteroid.utils

/*!
    \qmltype UnitSystem
    \inqmlmodule org.asteroid.controls

    \brief Miles or kilometres: the one rule every app uses for distances,
    paces, heights and weights.

    Stock (Fitbit on the watch, \c{utn.java a()} and the profile flow of
    \c{uth.java}) takes the account's distance unit: "METRIC" is metric, "US"
    is imperial. Without one it takes the unit of the default locale's
    country (\c{tzc.java b()}): imperial for the US, Liberia and Myanmar,
    metric for every other country, Great Britain included (stock's UnitType
    GB still writes kilometres, \c{yia.java}). Settings' health profile uses
    the same split (ICU's measurement system is not "US",
    \c{ProfileModel.java}).

    Here, in this order:
    \list 1
    \li the phone's unit system, \c{/org/asteroidos/settings/imperial-units}
        (asteroid-btsyncd writes Gadgetbridge's unit setting there): true
        (or "true") miles, false (or "false") kilometres;
    \li unset: the region's, imperialRegions (US, LR, MM) imperial, every
        other region metric. The region is the country of the watch's time
        zone (ZoneInfo, the zone's line in zone.tab), else the region of the
        language ("en_GB": GB), else none (metric). The language list offers
        one English (en_GB) and one region for most languages, so the zone
        stands for the country a stock locale names (as the emergency
        number's region, the launcher's sosRegion).
    \endlist

    imperial() is a plain binding:
    \c{readonly property bool imperial: UnitSystem.imperial()} follows the
    key and the time zone. Its argument is not used; a long-lived caller
    passes a value that changes with the language (the launcher's
    \c{localeManager.localeRevision}) so the language's region is read again.
    Nothing runs on its own.
*/
QtObject {
    id: us

    // stock tzc.java b(): the countries whose default unit is imperial
    readonly property var imperialRegions: ["US", "LR", "MM"]

    property ConfigurationValue _units: ConfigurationValue {
        key: "/org/asteroidos/settings/imperial-units"
    }
    // the inputs; tests replace them (and put the bindings back)
    property var _phoneValue: _units.value
    property string _zone: ZoneInfo.zone
    // "" is the app's locale (Qt.locale().name) when asked
    property string localeName: ""

    // the phone's answer: true (miles), false (kilometres), undefined (not sent: a dconf key that is unset)
    function phoneUnits(v) {
        if (v === true || v === "true")
            return true
        if (v === false || v === "false")
            return false
        return undefined
    }

    // the region: the zone's country (ISO 3166 alpha-2) first, then the language's region ("en_GB": GB,
    // "zh_Hant_TW": TW), else ""
    function region(zoneCountry, name) {
        var z = String(zoneCountry || "").toUpperCase()
        if (/^[A-Z]{2}$/.test(z))
            return z
        var parts = String(name || "").split(/[_\-.@]/)
        for (var i = parts.length - 1; i >= 1; i--) {
            if (/^[A-Za-z]{2}$/.test(parts[i]))
                return parts[i].toUpperCase()
        }
        return ""
    }

    function imperialRegion(r) {
        return imperialRegions.indexOf(String(r || "").toUpperCase()) >= 0
    }

    // the rule, from its three inputs
    function imperialFor(phone, zoneCountry, name) {
        var p = phoneUnits(phone)
        if (p !== undefined)
            return p
        return imperialRegion(region(zoneCountry, name))
    }

    // the watch's region now ("" none)
    function currentRegion(revision) {
        return region(ZoneInfo.country(_zone), localeName !== "" ? localeName : Qt.locale().name)
    }

    // true: miles (and feet, inches, pounds); false: kilometres (centimetres, kilograms)
    function imperial(revision) {
        var p = phoneUnits(_phoneValue)
        if (p !== undefined)
            return p
        return imperialRegion(currentRegion(revision))
    }
}
