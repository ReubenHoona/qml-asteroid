// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R16 C-controls: Theme's Display size & text rules (Settings > Display; every control's size and type follow them):
// the display-density key (dpi, 100..1280, else automatic; a string value too), every step Settings offers
// (densitySteps) is one the rule accepts and the default is among them, the font scale (0.5..3, else 1), Bold text
// (+300, capped at 1000) on weight() and on every type role, the type roles scale with density x font scale, and
// the right-to-left languages (isRtlLanguage, a Hebrew or Arabic locale mirrors: layoutDirection, gradient angles).
// No dconf is written: the tests replace the raw values (_densityValue, _fontScaleValue, _boldValue, _locale).
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R16Theme"

    property var saved: ({})

    function initTestCase() {
        saved = { d: Theme._densityValue, f: Theme._fontScaleValue, b: Theme._boldValue, l: Theme._locale }
    }
    function cleanup() {
        Theme._densityValue = saved.d
        Theme._fontScaleValue = saved.f
        Theme._boldValue = saved.b
        Theme._locale = saved.l
    }

    function test_01_density_key() {
        Theme._densityValue = 320
        compare(Theme.density, 2.0)
        compare(Theme.dp(10), 20)
        Theme._densityValue = 284
        fuzzyCompare(Theme.density, 284 / 160, 1e-9)
        Theme._densityValue = "301"
        fuzzyCompare(Theme.density, 301 / 160, 1e-9, "a string value is read too")
        Theme._densityValue = 0
        compare(Theme.density, Theme.autoDensity, "0: automatic")
        Theme._densityValue = 99
        compare(Theme.density, Theme.autoDensity, "below 100 dpi: automatic")
        Theme._densityValue = 1281
        compare(Theme.density, Theme.autoDensity, "above 1280 dpi: automatic")
        Theme._densityValue = undefined
        compare(Theme.density, Theme.autoDensity, "no value: automatic")
        Theme._densityValue = "garbage"
        compare(Theme.density, Theme.autoDensity, "not a number: automatic")
    }

    function test_02_density_steps_are_accepted() {
        var s = Theme.densitySteps
        verify(s.length >= 3, "at least three steps: " + JSON.stringify(s))
        verify(s.indexOf(Theme.defaultDensityDpi) >= 0, "the default is a step: " + JSON.stringify(s))
        for (var i = 0; i < s.length; i++) {
            verify(s[i] >= 100 && s[i] <= 1280, "step " + s[i] + " is one the density rule accepts")
            if (i > 0)
                verify(s[i] > s[i - 1], "ascending, no repeats: " + JSON.stringify(s))
            Theme._densityValue = s[i]
            fuzzyCompare(Theme.density, s[i] / 160, 1e-9, "step " + s[i] + " takes effect")
        }
        // the 384 px screen of the harness: stock's three Pixel Watch 2 steps
        if (Theme._screenPx === 384)
            compare(JSON.stringify(s), JSON.stringify([284, 301, 320]))
    }

    function test_03_font_scale() {
        Theme._densityValue = 320
        Theme._fontScaleValue = 1.24
        fuzzyCompare(Theme.sp(10), 10 * 2 * 1.24, 1e-9)
        for (var i = 0; i < Theme.fontScaleSteps.length; i++) {
            Theme._fontScaleValue = Theme.fontScaleSteps[i]
            fuzzyCompare(Theme.fontScale, Theme.fontScaleSteps[i], 1e-9, "every Font size step is accepted")
        }
        Theme._fontScaleValue = 0.4
        compare(Theme.fontScale, 1.0, "below 0.5: 1")
        Theme._fontScaleValue = 3.5
        compare(Theme.fontScale, 1.0, "above 3: 1")
        Theme._fontScaleValue = "1.12"
        fuzzyCompare(Theme.fontScale, 1.12, 1e-9, "a string value is read too")
        Theme._fontScaleValue = "x"
        compare(Theme.fontScale, 1.0, "not a number: 1")
    }

    function test_04_type_scales_with_density_and_font_scale() {
        Theme._densityValue = 320
        Theme._fontScaleValue = 1.0
        var base = {}
        var roles = Theme.typeRoles.concat(Theme.m2TypeRoles)
        verify(roles.length > 10)
        for (var i = 0; i < roles.length; i++)
            base[roles[i]] = Theme.type[roles[i]].pixelSize
        Theme._fontScaleValue = 1.18
        for (i = 0; i < roles.length; i++)
            fuzzyCompare(Theme.type[roles[i]].pixelSize, base[roles[i]] * 1.18, 1e-6, roles[i] + " follows the font scale")
        Theme._fontScaleValue = 1.0
        Theme._densityValue = 284
        for (i = 0; i < roles.length; i++)
            fuzzyCompare(Theme.type[roles[i]].pixelSize, base[roles[i]] * 284 / 320, 1e-6, roles[i] + " follows the density")
    }

    function test_05_bold_text() {
        Theme._boldValue = false
        compare(Theme.weight(400), 400)
        var plain = {}
        var roles = Theme.typeRoles
        for (var i = 0; i < roles.length; i++)
            plain[roles[i]] = Theme.type[roles[i]].weight
        Theme._boldValue = true
        verify(Theme.boldText)
        compare(Theme.weight(400), 700)
        compare(Theme.weight(800), 1000, "capped at 1000")
        for (i = 0; i < roles.length; i++)
            compare(Theme.type[roles[i]].weight, Math.min(1000, plain[roles[i]] + 300), roles[i] + " is bolder")
        Theme._boldValue = "true"
        verify(Theme.boldText, "the string \"true\" too")
        Theme._boldValue = "false"
        verify(!Theme.boldText)
        compare(Theme.weight(400), 400)
    }

    function test_06_right_to_left() {
        var rtl = ["ar", "ar_EG", "he_IL", "iw", "fa-IR", "ur_PK", "ckb_IQ", "bqi-IR", "ps", "sd", "ug_CN", "yi", "dv_MV"]
        for (var i = 0; i < rtl.length; i++)
            verify(Theme.isRtlLanguage(rtl[i]), rtl[i] + " is right to left")
        var ltr = ["en_GB", "de_DE", "fr", "ko_KR", "zh_CN", "", "a", "C", "arn_CL", "hea", "ru_RU", "sw_KE"]
        for (i = 0; i < ltr.length; i++)
            verify(!Theme.isRtlLanguage(ltr[i]), "\"" + ltr[i] + "\" is left to right")
        if (Theme.forceRtl) {
            skip("Force RTL is on in this database")
        }
        Theme._locale = Qt.locale("he_IL")
        verify(Theme.rtl, "Hebrew mirrors")
        compare(Theme.layoutDirection, Qt.RightToLeft)
        compare(Theme.cardGradientAngle, 225)
        compare(Theme.buttonGradientAngle, 45)
        Theme._locale = Qt.locale("ar_EG")
        verify(Theme.rtl, "Arabic mirrors")
        Theme._locale = Qt.locale("en_GB")
        verify(!Theme.rtl)
        compare(Theme.layoutDirection, Qt.LeftToRight)
        compare(Theme.cardGradientAngle, 315)
        compare(Theme.buttonGradientAngle, 135)
    }
}
