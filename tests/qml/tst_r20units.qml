// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R20-B: UnitSystem (org.asteroid.controls), the one miles-or-kilometres rule of every app, and ZoneInfo
// (org.asteroid.utils), the country of a time zone. Stock: the account's distance unit, else the default locale's
// country, imperial only for US, LR and MM (Fitbit tzc.java b(); GB is metric). Here the phone's unit
// (settings/imperial-units), else the time zone's country, else the language's region.
// Needs org.asteroid.utils of this checkout (the harness's UTILS=checkout) and the rootfs zone.tab. The zones are
// neutral examples; the inputs are replaced through the singleton's own properties (nothing is written to dconf)
// and put back after each test.
// run-qemu: utils
import QtQuick
import QtTest
import org.asteroid.controls
import org.asteroid.utils

TestCase {
    id: tc
    name: "R20Units"

    // a long-lived reader, as the apps bind it
    Item {
        id: reader
        readonly property bool imperial: UnitSystem.imperial()
    }

    function cleanup() {
        UnitSystem._phoneValue = Qt.binding(function() { return UnitSystem._units.value })
        UnitSystem._zone = Qt.binding(function() { return ZoneInfo.zone })
        UnitSystem.localeName = ""
    }
    // the rule's inputs: the phone's value (undefined: not sent), a zone id, a language
    function use(phone, zone, lang) {
        UnitSystem._phoneValue = phone
        UnitSystem._zone = zone
        UnitSystem.localeName = lang
    }

    function test_01_zone_country() {
        compare(ZoneInfo.country("Europe/Berlin"), "DE")
        compare(ZoneInfo.country("Europe/London"), "GB")
        compare(ZoneInfo.country("America/New_York"), "US")
        compare(ZoneInfo.country("America/Chicago"), "US")
        compare(ZoneInfo.country("Africa/Monrovia"), "LR")
        compare(ZoneInfo.country("Asia/Tokyo"), "JP")
        compare(ZoneInfo.country("Etc/UTC"), "", "a zone without a country")
        compare(ZoneInfo.country("UTC"), "")
        compare(ZoneInfo.country("Mars/Olympus_Mons"), "", "an unknown id")
        compare(ZoneInfo.country(""), "")
        compare(ZoneInfo.country("XXX-12"), "", "a POSIX rule is no zone")
    }

    function test_02_region() {
        compare(UnitSystem.region("DE", "en_GB"), "DE", "the zone's country first")
        compare(UnitSystem.region("", "en_GB"), "GB", "else the language's region")
        compare(UnitSystem.region("", "zh_Hant_TW"), "TW")
        compare(UnitSystem.region("", "pt-BR"), "BR")
        compare(UnitSystem.region("", "eo"), "", "a language without a region")
        compare(UnitSystem.region("", "C"), "")
        compare(UnitSystem.region("", ""), "")
        compare(UnitSystem.region("us", ""), "US", "case")
    }

    function test_03_stock_table() {
        verify(UnitSystem.imperialRegion("US"))
        verify(UnitSystem.imperialRegion("LR"))
        verify(UnitSystem.imperialRegion("MM"))
        verify(!UnitSystem.imperialRegion("GB"), "stock: Great Britain gets kilometres")
        verify(!UnitSystem.imperialRegion("DE"))
        verify(!UnitSystem.imperialRegion("CA"))
        verify(!UnitSystem.imperialRegion("PR"))
        verify(!UnitSystem.imperialRegion(""), "no region: metric")
    }

    // the three cases of the finding and the work order, through the whole rule (zone id -> country)
    function test_04_en_GB_language_metric_zone_is_metric() {
        use(undefined, "Europe/Berlin", "en_GB")
        verify(!UnitSystem.imperial(), "an en_GB language in a metric country: kilometres")
        compare(UnitSystem.currentRegion(), "DE")
        use(undefined, "Europe/London", "en_GB")
        verify(!UnitSystem.imperial(), "GB itself: kilometres, as stock")
    }
    function test_05_en_US_language_US_zone_is_imperial() {
        use(undefined, "America/New_York", "en_US")
        verify(UnitSystem.imperial())
        compare(UnitSystem.currentRegion(), "US")
    }
    function test_06_unknown_zone_falls_back_to_the_language() {
        use(undefined, "Mars/Olympus_Mons", "en_US")
        verify(UnitSystem.imperial(), "unknown zone, en_US: the language's US")
        use(undefined, "Etc/UTC", "en_GB")
        verify(!UnitSystem.imperial(), "no country, en_GB: GB, metric")
        use(undefined, "", "de_DE")
        verify(!UnitSystem.imperial(), "no zone, de_DE: metric")
        use(undefined, "", "eo")
        verify(!UnitSystem.imperial(), "no zone, no region: metric")
    }
    function test_07_zone_wins_over_the_language() {
        use(undefined, "America/Chicago", "en_GB")
        verify(UnitSystem.imperial(), "en_GB in a US zone: the zone's country")
        use(undefined, "Europe/Berlin", "en_US")
        verify(!UnitSystem.imperial(), "en_US in a metric country: the zone's country")
    }
    function test_08_phone_wins() {
        use(true, "Europe/Berlin", "en_GB")
        verify(UnitSystem.imperial(), "the phone's miles")
        use("true", "Europe/Berlin", "en_GB")
        verify(UnitSystem.imperial(), "a string value")
        use(false, "America/New_York", "en_US")
        verify(!UnitSystem.imperial(), "the phone's kilometres")
        use("false", "America/New_York", "en_US")
        verify(!UnitSystem.imperial())
        use("", "America/New_York", "en_US")
        verify(UnitSystem.imperial(), "an empty value is not sent")
        use(null, "Europe/Berlin", "en_US")
        verify(!UnitSystem.imperial(), "null is not sent")
    }
    function test_09_pure_rule() {
        verify(!UnitSystem.imperialFor(undefined, "DE", "en_GB"))
        verify(UnitSystem.imperialFor(undefined, "US", "en_US"))
        verify(UnitSystem.imperialFor(undefined, "", "en_US"))
        verify(!UnitSystem.imperialFor(undefined, "", "en_GB"))
        verify(UnitSystem.imperialFor(true, "DE", "de_DE"))
        verify(!UnitSystem.imperialFor(false, "US", "en_US"))
    }
    function test_10_a_binding_follows_the_inputs() {
        use(undefined, "Europe/Berlin", "en_GB")
        verify(!reader.imperial)
        UnitSystem._zone = "America/New_York"
        verify(reader.imperial, "the zone changed")
        UnitSystem._phoneValue = false
        verify(!reader.imperial, "the phone's value came")
        UnitSystem._phoneValue = undefined
        UnitSystem._zone = "Etc/UTC"
        UnitSystem.localeName = "en_US"
        verify(reader.imperial, "the language")
    }
    function test_11_zone_property() {
        // the zone in force is some string (its value is the test machine's, not checked); its country is a code or ""
        verify(typeof ZoneInfo.zone === "string")
        var c = ZoneInfo.systemCountry()
        verify(c === "" || /^[A-Z]{2}$/.test(c))
    }
}
