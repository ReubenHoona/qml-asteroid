/*
 * Copyright (C) 2026 Reuben Horner
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as
 * published by the Free Software Foundation, either version 2.1 of the
 * License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */
pragma Singleton

import QtQuick
import QtQuick.Window
import Nemo.Configuration
import org.asteroid.utils
import org.asteroid.controls

/*!
    \qmltype Theme
    \inqmlmodule org.asteroid.controls

    \brief One source of the Wear OS (Material 3) design tokens: type,
    colour, state alphas, shapes, spacing, component sizes and round-screen
    margins.

    The values are those of the Pixel Watch 2 system build CP3A (Settings
    and system UI build the same MaterialTheme), in pixels for the current
    screen: write sizes as \c{Theme.dp(x)} and text as \c{Theme.sp(x)} so the
    "Display size & text" settings (display size, font size, bold text)
    apply everywhere.

    \list
    \li \c{Theme.type.<role>}: the 21 type roles, each
        {pixelSize, lineHeight, weight, width, roundness, opsz,
         letterSpacing, letterSpacingBottom, axes}; Label binds them through
         its \c role property.
    \li \c{Theme.color.<role>}: plain \c color properties. The values are
        stock's "No theme" until the Color theme (Settings > Display >
        Color theme: \c colorSource, \c colorPresets) replaces them live.
    \li \c{Theme.alpha.*}, \c{Theme.shape.*}, \c{Theme.space.*},
        \c{Theme.size.*}, \c{Theme.margin.*}.
    \li \c{Theme.materialVersion}: 3, or 2 in an application that sets
        \c{materialVersion: 2} on its \l Application (stock's Clock,
        Contacts, Phone and Messages are Wear Material 2 apps): the colour
        roles then come from the fixed \c{Theme.m2Palette}, never from the
        Color theme.
    \endlist

    Dims stays for upstream and third-party applications.
*/
QtObject {
    id: theme

    /* ---- Density and scale (Settings > Display > Display size & text) ---- */

    // Wear OS screens are laid out in dp; the Pixel Watch 2 screen is
    // 192 dp wide (384 px at 320 dpi = 2.0 px per dp). Other screens keep
    // the same layout by scaling to their shortest side.
    readonly property real _screenPx: {
        var w = Screen.desktopAvailableWidth
        var h = Screen.desktopAvailableHeight + DeviceSpecs.flatTireHeight
        var m = Math.min(w, h)
        return m > 0 ? m : 384
    }
    /*! The automatic density in px per dp: 2.0 on the Pixel Watch 2. */
    readonly property real autoDensity: _screenPx / 192
    /*! The default density in dpi (ro.sf.lcd_density): 320 on the Pixel Watch 2. */
    readonly property int defaultDensityDpi: Math.round(autoDensity * 160)
    /*!
        The "Display size" steps in dpi, smallest first, as stock computes
        them (settings DisplaySizeCalculator.getDisplaySizeList(), with
        config_minDisplayStepSize_dp 12 and config_minDisplayTargetSize_dp
        192, VALUES.tsv): the default target width w = px * 160 / dpi (192 dp),
        step = max(12, (w - 192) / 3), two smaller sizes floor(px * 160 /
        (w + k * step)) for k = 1, 2, the default dpi, and larger sizes while
        w - k * step >= 192 (none on a 192 dp screen). Pixel Watch 2: 284,
        301, 320. The display-density key stores one of these integers.
    */
    readonly property var densitySteps: {
        var px = Math.round(_screenPx), def = defaultDensityDpi
        var w = Math.floor(px * 160 / def), minW = 192
        var step = Math.max(12, Math.floor((w - minW) / 3))
        var l = []
        for (var k = 1; k <= 2; k++)
            l.push(Math.floor(px * 160 / (w + step * k)))
        l.push(def)
        for (var t = w - step; t >= minW; t -= step)
            l.push(Math.floor(px * 160 / t))
        return l.sort(function (a, b) { return a - b })
    }
    /*!
        The "Font size" steps (arrays.xml text_size_entries): Small, Default,
        Medium, Large, Larger, Largest.
    */
    readonly property var fontScaleSteps: [0.94, 1.0, 1.06, 1.12, 1.18, 1.24]
    /*! Bold text adds this to every weight (font_weight_adjustment), cap 1000. */
    readonly property int boldWeightAdjustment: 300

    property ConfigurationValue _densitySetting: ConfigurationValue {
        key: "/org/asteroidos/ux/display-density"
        defaultValue: 0
    }
    property ConfigurationValue _fontScaleSetting: ConfigurationValue {
        key: "/org/asteroidos/ux/font-scale"
        defaultValue: 1.0
    }
    property ConfigurationValue _boldSetting: ConfigurationValue {
        key: "/org/asteroidos/ux/bold-text"
        defaultValue: false
    }

    // the raw key values (tests replace these instead of writing dconf)
    property var _densityValue: _densitySetting.value
    property var _fontScaleValue: _fontScaleSetting.value
    property var _boldValue: _boldSetting.value

    /*!
        Pixels per dp. The display-density key (type i) is a density in dpi,
        like stock's forced display density (284, 301 or 320 on the Pixel
        Watch 2): density = dpi / 160. 0 (default), or anything outside
        100..1280 dpi, is automatic.
    */
    readonly property real density: {
        var d = Number(_densityValue)
        return (d >= 100 && d <= 1280) ? d / 160 : autoDensity
    }
    /*! The font scale (1.0 by default). */
    readonly property real fontScale: {
        var s = Number(_fontScaleValue)
        return (s >= 0.5 && s <= 3) ? s : 1.0
    }
    /*! Bold text is on. */
    readonly property bool boldText: _boldValue === true || _boldValue === "true"
    /*! Added to every type weight: 0, or 300 with Bold text. */
    readonly property int weightAdjust: boldText ? boldWeightAdjustment : 0

    /*! Returns \a x dp in pixels. */
    function dp(x: real): real { return x * density }
    /*! Returns \a x sp in pixels (dp times the font scale). */
    function sp(x: real): real { return x * density * fontScale }
    /*! A type weight with the Bold text adjustment, capped at 1000. */
    function weight(w: int): int { return Math.min(1000, w + weightAdjust) }

    /*! The screen in dp. */
    readonly property real screenWidthDp: Screen.desktopAvailableWidth > 0 ? Screen.desktopAvailableWidth / density : 192
    readonly property real screenHeightDp: (Screen.desktopAvailableHeight + DeviceSpecs.flatTireHeight) > 0
                                           ? (Screen.desktopAvailableHeight + DeviceSpecs.flatTireHeight) / density : 192
    /*! Wear OS treats screens 225 dp and wider as large (materialcore ResourcesKt.java:10-15). */
    readonly property bool isLargeScreen: screenWidthDp >= 225

    /* ---- Layout direction (locale-formats-05) ---- */

    /*! The locale whose text direction the layout follows (tests and previews set it). */
    property var _locale: Qt.locale()
    /*!
        The language is written right to left (Arabic, Hebrew, Persian,
        Sorani, Bakhtiari ...): Application mirrors its whole layout
        (\c LayoutMirroring.enabled) and the directional icons flip.
        Stock: supportsRtl in every system app, Start/End layouts follow the
        locale. Not mirrored, as stock: the swipe back and the swipe to
        dismiss (BasicSwipeToDismissBox "regardless of layout direction"),
        the keyboard keys, media transport, arcs that run clockwise.
    */
    readonly property bool rtl: rtlFor(forceRtl, _locale.textDirection === Qt.RightToLeft || isRtlLanguage(_locale.name)
                                                 || isRtlLanguage(Qt.uiLanguage))
    /* C-19: Developer options > Force RTL Layout (stock debug.force_rtl: every screen right to left, whatever the
       language; Settings puts it back off when developer options go off) */
    property ConfigurationValue _forceRtlSetting: ConfigurationValue {
        key: "/org/asteroidos/developer/force-rtl"
        defaultValue: false
    }
    /*! Developer options > Force RTL Layout is on. */
    readonly property bool forceRtl: _forceRtlSetting.value === true || _forceRtlSetting.value === "true"
    /*! Right to left when forced (\a force: a bool, or dconf's string) or when the language is written so. */
    function rtlFor(force, languageRtl) {
        return force === true || force === "true" || languageRtl === true
    }
    /*!
        The language codes written right to left that the language list offers (and a few more), for the
        locales Qt's own database lacks (Bakhtiari, \c bqi, reads as the C locale): the code of a locale name
        like \c bqi_IR or \c ckb-IQ.
    */
    readonly property var rtlLanguages: ["ar", "arc", "azb", "bqi", "ckb", "dv", "fa", "glk", "he", "iw", "ks", "lrc", "mzn",
                                         "pnb", "ps", "sd", "ug", "ur", "yi"]
    /*! The locale name (\c ar_EG, \c he, \c bqi-IR ...) is of a language written right to left. */
    function isRtlLanguage(name: string): bool {
        if (!name || name.length < 2)
            return false
        var code = String(name).split(/[_.@-]/)[0].toLowerCase()
        return rtlLanguages.indexOf(code) >= 0
    }
    /*! \c Qt.RightToLeft or \c Qt.LeftToRight, for \c layoutDirection of views and positioners. */
    readonly property int layoutDirection: rtl ? Qt.RightToLeft : Qt.LeftToRight
    /*! wear_card_gradient_angle: 315, and 225 in a right to left layout (values-ldrtl). */
    readonly property int cardGradientAngle: rtl ? 225 : 315
    /*! wear_button_gradient_angle: 135, and 45 in a right to left layout (wear_button_gradient_angle_rtl). */
    readonly property int buttonGradientAngle: rtl ? 45 : 135
    /*!
        The start and end of a gradient line for an Android gradient \a angle
        (degrees: 0 left to right, 90 bottom to top, 315 top-left to
        bottom-right, 225 top-right to bottom-left) over a \a w x \a h box,
        for a \c LinearGradient: { x1, y1, x2, y2 }, running through the centre
        and reaching the corners at 45 degrees.
    */
    function gradientLine(angle: real, w: real, h: real): var {
        var a = angle * Math.PI / 180
        var dx = Math.cos(a), dy = -Math.sin(a)
        var half = (Math.abs(dx) * w + Math.abs(dy) * h) / 2
        return { "x1": w / 2 - dx * half, "y1": h / 2 - dy * half, "x2": w / 2 + dx * half, "y2": h / 2 + dy * half }
    }

    /* ---- Material version ---- */

    /*!
        The Wear Material generation the application is drawn in: 3 (Wear
        Material 3, the default: the system screens, Settings, Media) or 2
        (Wear Material 2). On Wear OS 6 (the emulator, BP2A.250605) Clock
        (Stopwatch, Timer, Alarm), Contacts, Phone and Messages are still
        Material 2 apps with fixed colours, not themed. \l Application
        writes its own \c materialVersion here; each application is its own
        process, so the choice stays local to it. Under 2:
        \list
        \li the colour roles are \l m2Roles (the \l m2Palette values) and
            the Color theme is not applied;
        \li \c{color.timeText} is #FFFFFF;
        \li numeralSmall and numeralMedium are weight 400;
        \li \l Button rows take the Material 2 chip colours and
            \l StatusPage the Material 2 status text.
        \endlist
    */
    property int materialVersion: 3

    /* ---- Typography ---- */

    /*!
        The system font family. Stock uses Google Sans Flex (never copied
        from the firmware); until an open-licence flex font is installed
        this is the image's Noto Sans.
    */
    property string fontFamily: "Noto Sans"

    /*! OpenType features for numbers that change (timers, pickers): tabular digits. */
    readonly property var tabularNumerals: ({ "tnum": 1 })

    /*
     * The CP3A type scale in sp: size, line height, weight, width (wdth),
     * tracking (top, bottom for the curved roles). Roundness (ROND) is 100
     * on every role and opsz follows the size.
     * Settings v2 ui/theme/tokens/TypeScaleTokens.java:83-213,
     * TypeVariationTokens.java:33-53; PixelWatchSysUi mmo.java:135-265.
     */
    readonly property var _typeScale: ({
        displayLarge:      [40, 44, 450, 100, 0,   0],
        displayMedium:     [30, 34, 500, 100, 0,   0],
        displaySmall:      [24, 26, 500, 100, 0,   0],
        titleLarge:        [18, 20, 500, 100, 0,   0],
        titleMedium:       [16, 18, 550, 100, 0.2, 0.2],
        titleSmall:        [14, 16, 550, 100, 0.4, 0.4],
        labelLarge:        [20, 22, 500, 100, 0.4, 0.4],
        labelMedium:       [15, 18, 500,  90, 0.4, 0.4],
        labelSmall:        [13, 16, 500,  84, 0.4, 0.4],
        bodyLarge:         [16, 18, 450,  90, 0.4, 0.4],
        bodyMedium:        [14, 16, 450,  90, 0.4, 0.4],
        bodySmall:         [12, 14, 500,  86, 0.4, 0.4],
        bodyExtraSmall:    [10, 12, 500,  84, 0.4, 0.4],
        numeralExtraLarge: [60, 60, 550, 100, 0,   0],
        numeralLarge:      [50, 50, 599, 100, 0,   0],
        numeralMedium:     [40, 40, 599, 100, 0,   0],
        numeralSmall:      [30, 30, 599, 100, 0,   0],
        numeralExtraSmall: [24, 24, 550, 100, 0,   0],
        arcLarge:          [18, 22, 599, 100, 0.4, 1.6],
        arcMedium:         [15, 18, 599,  90, 0.6, 1.4],
        arcSmall:          [14, 16, 550,  90, 0.6, 1.4]
    })

    /*
     * The weight a role asks the installed static family for, where it is
     * not the CP3A weight. Noto Sans has faces at 100 steps only, and Qt
     * matches 550 upwards to SemiBold (600); stock's page and dialog titles
     * (titleMedium, titleSmall 550 in Google Sans Flex) are narrower than
     * either face, so these two take Medium (500): "Connectivity" in
     * titleMedium is 194 px wide instead of 200 (stock 182). axes.wght keeps
     * the CP3A weight for a variable font; drop this map with one (WO-R2).
     */
    readonly property var _staticWeight: ({ titleMedium: 500, titleSmall: 500 })

    /*
     * The roles whose weight differs in a Material 2 application
     * (materialVersion 2): the emulator's Clock, Phone and Contacts draw
     * their numerals in regular weight (S27, S28-c, S31-c: stroke about
     * 5.5 px on a 42-45 px digit; at 599 the dialpad '0' stroke is about
     * 7 px).
     */
    readonly property var _m2Weight: ({ numeralSmall: 400, numeralMedium: 400 })

    /*
     * The Wear Material 2 type scale (androidx.wear.compose.material
     * Typography defaults) in sp: size, line height, weight, tracking. The
     * width is 100. A Material 2 application's text uses these where the
     * stock one does: its status text is body1 (S30: 23 px cap, 40 px line
     * pitch).
     */
    readonly property var _m2TypeScale: ({
        display1: [40, 46, 500, 0.5],
        display2: [34, 40, 500, 1.0],
        display3: [30, 36, 500, 0.8],
        title1:   [24, 28, 500, 0.2],
        title2:   [20, 24, 500, 0.2],
        title3:   [16, 20, 500, 0.2],
        body1:    [16, 20, 400, 0.18],
        body2:    [14, 18, 400, 0.2],
        button:   [15, 19, 700, 0.38],
        caption1: [14, 18, 500, 0.1],
        caption2: [12, 16, 500, 0.1],
        caption3: [10, 14, 500, 0.1]
    })

    /*! The names of the 21 type roles. */
    readonly property var typeRoles: Object.keys(_typeScale)
    /*! The names of the 12 Wear Material 2 type roles (display1 ... caption3). */
    readonly property var m2TypeRoles: Object.keys(_m2TypeScale)

    /*!
        The type roles in pixels for the current density, font scale and
        Bold text: \c{Theme.type.bodyLarge.pixelSize} and so on. \c weight
        is what the role asks the installed family for, \c{axes.wght} the
        CP3A weight (they differ for titleMedium and titleSmall). The 12
        Material 2 roles (\l m2TypeRoles: \c body1 ...) are here too; under
        \l materialVersion 2 numeralSmall and numeralMedium are weight 400.
    */
    readonly property var type: {
        var out = {}
        var k = density * fontScale
        var adj = weightAdjust
        var m2 = materialVersion === 2
        for (var name in _typeScale) {
            var r = _typeScale[name]
            var w = Math.min(1000, (m2 && _m2Weight[name] !== undefined ? _m2Weight[name] : r[2]) + adj)
            var face = _staticWeight[name] !== undefined ? Math.min(1000, _staticWeight[name] + adj) : w
            out[name] = {
                pixelSize: r[0] * k,
                lineHeight: r[1] * k,
                weight: face,
                width: r[3],
                roundness: 100,
                opsz: r[0],
                letterSpacing: r[4] * k,
                letterSpacingBottom: r[5] * k,
                axes: { "wght": w, "wdth": r[3], "ROND": 100, "opsz": r[0] }
            }
        }
        for (var name2 in _m2TypeScale) {
            var s = _m2TypeScale[name2]
            var w2 = Math.min(1000, s[2] + adj)
            out[name2] = {
                pixelSize: s[0] * k,
                lineHeight: s[1] * k,
                weight: w2,
                width: 100,
                roundness: 0,
                opsz: s[0],
                letterSpacing: s[3] * k,
                letterSpacingBottom: s[3] * k,
                axes: { "wght": w2, "wdth": 100, "ROND": 0, "opsz": s[0] }
            }
        }
        return out
    }

    /* ---- Colour roles: stock "No theme" (AndroidOverlayPixelWatch) ---- */

    /*!
        The static palette (GoogleMaterialThemeKt.java:47-77 reading the
        Pixel overlay's system colours). Surfaces that are never themed
        (the power menu, config_customGlobalActionColors) read these.
    */
    readonly property var staticPalette: ({
        primary: "#DBE2F9",
        primaryDim: "#CDD4EB",
        primaryContainer: "#404759",
        onPrimary: "#383F51",
        onPrimaryContainer: "#D9E0F7",
        secondary: "#E0E2EF",
        secondaryDim: "#D1D4E1",
        secondaryContainer: "#434751",
        onSecondary: "#3C3F49",
        onSecondaryContainer: "#DDDFED",
        tertiary: "#D4C7FF",
        tertiaryDim: "#C6B8F9",
        tertiaryContainer: "#B8ABEB",
        onTertiary: "#352960",
        onTertiaryContainer: "#2A1E55",
        surfaceContainerLow: "#24262B",
        surfaceContainer: "#2F3036",
        surfaceContainerHigh: "#3A3B41",
        onSurface: "#E8E7EE",
        onSurfaceVariant: "#CECDD4",
        outline: "#A5A5AC",
        outlineVariant: "#85858C",
        background: "#000000",
        onBackground: "#FFFFFF",
        error: "#FFBEB9",
        errorDim: "#EA8C87",          // inferred (design-tokens AUDIT 5.1.3)
        errorContainer: "#77302E",
        onError: "#3C0507",
        onErrorContainer: "#FFD7D4"
    })

    /*!
        The Wear Material 2 palette (androidx.wear.compose.material Colors
        defaults). The emulator's Material 2 apps measure exactly these:
        surface and chips #303133 (S31 chip, S29-b body, S30-c row, S32
        chip); text, second lines and icons #FFFFFF (S31 'Favorites' and its
        star, S29-b '7:02 PM' and 'One time'); primary #AECBFA (S30-b search
        disc); secondary #FDE293 (S29-b switch thumb, S28-c 'Hour'); glyphs
        on light discs #303133 (S28-b '+', S28-c check, S30-b search).
    */
    readonly property var m2Palette: ({
        primary: "#AECBFA",
        primaryVariant: "#8AB4F8",
        secondary: "#FDE293",
        secondaryVariant: "#594F33",
        background: "#000000",
        surface: "#303133",
        error: "#EE675C",
        onPrimary: "#303133",
        onSecondary: "#303133",
        onBackground: "#FFFFFF",
        onSurface: "#FFFFFF",
        onSurfaceVariant: "#DADCE0",
        onError: "#000000"
    })

    /*!
        The 29 colour roles of a Material 2 application (\l materialVersion
        2): \l m2Palette mapped to the Material 3 roles: primary,
        primaryDim (primaryVariant) and onPrimary; secondary, secondaryDim
        and onSecondary (#FDE293, #FDE293, #303133); surfaceContainerLow
        and surfaceContainer (surface #303133) and surfaceContainerHigh
        #454648 (the S29-b switch segment); onSurface, onSurfaceVariant,
        background, onBackground, error and onError. Material 2 has no
        other roles, so the rest keep the static palette.
    */
    readonly property var m2Roles: {
        var p = m2Palette
        var m = Object.assign({}, staticPalette)
        m.primary = p.primary
        m.primaryDim = p.primaryVariant
        m.onPrimary = p.onPrimary
        m.secondary = p.secondary
        m.secondaryDim = p.secondary
        m.onSecondary = p.onSecondary
        m.surfaceContainerLow = p.surface
        m.surfaceContainer = p.surface
        m.surfaceContainerHigh = "#454648"
        m.onSurface = p.onSurface
        m.onSurfaceVariant = p.onSurfaceVariant
        m.background = p.background
        m.onBackground = p.onBackground
        m.error = p.error
        m.onError = p.onError
        return m
    }

    /*! The colour roles; plain properties so a colour theme can rebind them. */
    property QtObject color: QtObject {
        property color primary: theme.staticPalette.primary
        property color primaryDim: theme.staticPalette.primaryDim
        property color primaryContainer: theme.staticPalette.primaryContainer
        property color onPrimary
        property color onPrimaryContainer
        property color secondary: theme.staticPalette.secondary
        property color secondaryDim: theme.staticPalette.secondaryDim
        property color secondaryContainer: theme.staticPalette.secondaryContainer
        property color onSecondary
        property color onSecondaryContainer
        property color tertiary: theme.staticPalette.tertiary
        property color tertiaryDim: theme.staticPalette.tertiaryDim
        property color tertiaryContainer: theme.staticPalette.tertiaryContainer
        property color onTertiary
        property color onTertiaryContainer
        property color surfaceContainerLow: theme.staticPalette.surfaceContainerLow
        property color surfaceContainer: theme.staticPalette.surfaceContainer
        property color surfaceContainerHigh: theme.staticPalette.surfaceContainerHigh
        property color onSurface
        property color onSurfaceVariant
        property color outline: theme.staticPalette.outline
        property color outlineVariant: theme.staticPalette.outlineVariant
        property color background: theme.staticPalette.background
        property color onBackground
        property color error: theme.staticPalette.error
        property color errorDim: theme.staticPalette.errorDim
        property color errorContainer: theme.staticPalette.errorContainer
        property color onError
        property color onErrorContainer

        /*! Default text (LocalContentColor): white. */
        property color content: "#FFFFFF"
        /*! Icons in tonal buttons and rows (FilledTonalButtonTokens.java:23). */
        property color icon: primary
        /*! Time text: onBackground at tone 80 (TimeTextDefaults.java:16-20; inferred +/-1);
            onBackground #FFFFFF in a Material 2 application (S27-S31). */
        property color timeText: theme.materialVersion === 2 ? theme.m2Palette.onBackground : "#C6C6C6"
        /*! Captions: plain explanation text and footnotes between rows (the
            Wear OS 6 emulator's Settings S20-b, S21-b, S23-b: #9AA0A6). */
        property color caption: "#9AA0A6"
        /*! Disabled text and icons on a row that keeps its container (the
            Wear OS 6 emulator S23-b: 'Set time / 6:58 PM' #80868B on #2F3036). */
        property color disabledContentFlat: "#80868B"
        /*! The scrim behind the time text: black at 0.85 (TimeTextKt.java:89-90). */
        property color timeTextScrim: Qt.rgba(0, 0, 0, 0.85)
        /*! Scroll indicator thumb / track: tone 80 / tone 20 (ScrollIndicatorKt.java:269-273). */
        property color scrollThumb: "#C6C6C6"
        property color scrollTrack: "#303030"
        /*! The system UI's scroll indicator (RotaryInput.systemIndicator: the
            launcher's lists, stream and quick settings; Wear OS 6 emulator
            S04-b, S05, S07, S11): thumb #FFFFFF, track #4D4D4D. */
        property color scrollThumbSystem: "#FFFFFF"
        property color scrollTrackSystem: "#4D4D4D"
        /*! Slider track on a surface: black 30 % over surfaceContainer (SliderTokens). */
        property color sliderTrackOnSurface: "#212226"
        /*! InlineSlider: the unselected bar and the selected part (the Wear
            OS 6 emulator S24: #202124 and tertiary #D4C7FF). */
        property color sliderTrack: "#202124"
        property color sliderFill: tertiary
        /*! SwipeToReveal's expressive pill and disc (the Wear OS 6 emulator
            S34, S34-b: #343B4D). */
        property color swipeRevealContainer: "#343B4D"
        /*! The quick settings battery button while Battery Saver is on. */
        property color batterySaver: "#FEE170"
        /*! Phone call buttons and their glyphs (Phone 164.0; calls E09). A
            property named onCallAnswer does not compile in Qt 6.11 (read as a
            signal handler), so the glyph colours are *Content. */
        property color callDecline: "#EC928E"
        property color callDeclineContent: "#410E0B"
        property color callAnswer: "#93E5C3"
        property color callAnswerContent: "#003828"
        property color callOption: "#72E5BA"
        /*! The power menu keeps the static palette, never themed. */
        readonly property var powerMenu: theme.staticPalette

        // A declared property on<X> next to a property <x> does not take an
        // initial value in Qt 6.11 (read as a handler for <x>), so the
        // on* roles are set by Theme once it is complete (applyColorTheme).
    }

    /* ---- Color theme (Settings > Display > Color theme, design-tokens-08) ---- */

    /*
        Stock ClockworkSystemUI turns a seed colour into five tonal palettes
        (Wear V2 schemes) and overlays android:color/system_* with them; "No
        theme" means no overlay, i.e. the static palette above. Here
        PaletteGenerator (HCT maths, palette_core.h) does the same and
        applyColorTheme() writes the 29 roles to Theme.color, only when the
        setting or the face colours change (never on a tick, never in
        ambient). The static palette is Moonstone's NEUTRAL scheme exactly.
        A Material 2 application (materialVersion 2) is never themed: the
        emulator's Clock, Contacts and Phone keep their fixed colours under
        every Color theme, so it gets m2Roles whatever the keys say.

        dconf keys (all strings):
          /org/asteroidos/theme/color-source   "static" (No theme, default
              until the faces report colours), "preset" or "watchface"
              (Match watch face)
          /org/asteroidos/theme/seed           the preset's "#RRGGBB" seed
          /org/asteroidos/theme/accent         optional "#RRGGBB" accent
          /org/asteroidos/theme/style          optional "neutral",
              "tonal-spot", "vibrant", "expressive" or "content"; empty =
              the preset's own style, "content" for a colour that is no preset
          /org/asteroidos/theme/face-seed      the watch face's primary colour,
          /org/asteroidos/theme/face-accent    its accent colour (written by
              the launcher through reportFaceColors() when the face changes)
    */
    property ConfigurationValue _colorSourceSetting: ConfigurationValue {
        key: "/org/asteroidos/theme/color-source"
        defaultValue: "static"
    }
    property ConfigurationValue _colorSeedSetting: ConfigurationValue {
        key: "/org/asteroidos/theme/seed"
        defaultValue: ""
    }
    property ConfigurationValue _colorAccentSetting: ConfigurationValue {
        key: "/org/asteroidos/theme/accent"
        defaultValue: ""
    }
    property ConfigurationValue _colorStyleSetting: ConfigurationValue {
        key: "/org/asteroidos/theme/style"
        defaultValue: ""
    }
    property ConfigurationValue _faceSeedSetting: ConfigurationValue {
        key: "/org/asteroidos/theme/face-seed"
        defaultValue: ""
    }
    property ConfigurationValue _faceAccentSetting: ConfigurationValue {
        key: "/org/asteroidos/theme/face-accent"
        defaultValue: ""
    }

    // the raw key values (tests replace these instead of writing dconf)
    property var _colorSourceValue: _colorSourceSetting.value
    property var _colorSeedValue: _colorSeedSetting.value
    property var _colorAccentValue: _colorAccentSetting.value
    property var _colorStyleValue: _colorStyleSetting.value
    property var _faceSeedValue: _faceSeedSetting.value
    property var _faceAccentValue: _faceAccentSetting.value

    /*!
        The seed Match watch face uses until the face reports its colours
        (Moonstone, ColorThemeSettingsImpl jrx.java:35-46, hqt a()).
    */
    readonly property string colorDefaultSeed: "#9A9EAD"

    /*!
        The preset rows of the Color theme page in stock order (muy.java:40,
        seeds mmr.java:19-35, styles mmr.java:36), each {id, name, seed,
        style}. The page adds "Match watch face" first and "No theme" last.
    */
    readonly property var colorPresets: [
        { id: "moonstone", name: qsTrId("id-ctl-colorway-moonstone"), seed: "#9A9EAD", style: "neutral" },
        { id: "ivy", name: qsTrId("id-ctl-colorway-ivy"), seed: "#404945", style: "neutral" },
        { id: "porcelain", name: qsTrId("id-ctl-colorway-porcelain"), seed: "#CFC6B4", style: "neutral" },
        { id: "iris", name: qsTrId("id-ctl-colorway-iris"), seed: "#BAC3FF", style: "expressive" },
        { id: "lemongrass", name: qsTrId("id-ctl-colorway-lemongrass"), seed: "#DDEB78", style: "expressive" },
        { id: "jade", name: qsTrId("id-ctl-colorway-jade"), seed: "#B6CF90", style: "tonal-spot" },
        { id: "indigo", name: qsTrId("id-ctl-colorway-indigo"), seed: "#6F9BFF", style: "vibrant" },
        { id: "peony", name: qsTrId("id-ctl-colorway-peony"), seed: "#FF6F7F", style: "vibrant" }
    ]

    // the stock theme_style numbers (WearColorScheme.java:94-130)
    readonly property var _colorStyleIds: ({
        "neutral": 0, "tonal-spot": 1, "tonal_spot": 1, "vibrant": 2, "expressive": 3, "content": 6
    })

    function _normalColor(c) {
        var s = String(c === undefined || c === null ? "" : c).trim()
        return /^#?[0-9a-fA-F]{6}$/.test(s) ? ("#" + s.replace("#", "")).toUpperCase() : ""
    }

    function _resolveColorTheme(source, seedValue, accentValue, styleValue, faceSeed, faceAccent) {
        var src = String(source).toLowerCase()
        if (src !== "preset" && src !== "watchface")
            return { themed: false, source: "static", seed: "", accent: "", style: "", styleId: -1 }
        var seed, accent = ""
        if (src === "preset") {
            seed = _normalColor(seedValue)
            accent = _normalColor(accentValue)
        } else {
            seed = _normalColor(faceSeed)
            accent = _normalColor(faceAccent)
        }
        if (seed === "")
            seed = colorDefaultSeed
        var style = String(styleValue === undefined || styleValue === null ? "" : styleValue).toLowerCase()
        if (_colorStyleIds[style] === undefined) {
            style = "content"                 // a colour that is no preset
            for (var i = 0; i < colorPresets.length; i++)
                if (colorPresets[i].seed === seed) {
                    style = colorPresets[i].style
                    break
                }
        }
        return { themed: true, source: src, seed: seed, accent: accent, style: style, styleId: _colorStyleIds[style] }
    }

    /*! "static" (No theme), "preset" or "watchface" (Match watch face). */
    readonly property string colorSource: _colorTheme.source
    /*! The theme is applied (anything but No theme). */
    readonly property bool colorThemed: _colorTheme.themed
    /*! The seed in use, "#RRGGBB" ("" for No theme). */
    readonly property string colorSeed: _colorTheme.seed
    /*! The accent in use ("" = none). */
    readonly property string colorAccent: _colorTheme.accent
    /*! The scheme in use: neutral, tonal-spot, vibrant, expressive or content ("" for No theme). */
    readonly property string colorStyle: _colorTheme.style

    // re-evaluated only when one of the six keys changes
    readonly property var _colorTheme: _resolveColorTheme(_colorSourceValue, _colorSeedValue, _colorAccentValue,
                                                         _colorStyleValue, _faceSeedValue, _faceAccentValue)
    property string _appliedColorKey: ""

    function _setRoles(m) {
        color.primary = m.primary
        color.primaryDim = m.primaryDim
        color.primaryContainer = m.primaryContainer
        color.onPrimary = m.onPrimary
        color.onPrimaryContainer = m.onPrimaryContainer
        color.secondary = m.secondary
        color.secondaryDim = m.secondaryDim
        color.secondaryContainer = m.secondaryContainer
        color.onSecondary = m.onSecondary
        color.onSecondaryContainer = m.onSecondaryContainer
        color.tertiary = m.tertiary
        color.tertiaryDim = m.tertiaryDim
        color.tertiaryContainer = m.tertiaryContainer
        color.onTertiary = m.onTertiary
        color.onTertiaryContainer = m.onTertiaryContainer
        color.surfaceContainerLow = m.surfaceContainerLow
        color.surfaceContainer = m.surfaceContainer
        color.surfaceContainerHigh = m.surfaceContainerHigh
        color.onSurface = m.onSurface
        color.onSurfaceVariant = m.onSurfaceVariant
        color.outline = m.outline
        color.outlineVariant = m.outlineVariant
        color.background = m.background
        color.onBackground = m.onBackground
        color.error = m.error
        color.errorDim = m.errorDim
        color.errorContainer = m.errorContainer
        color.onError = m.onError
        color.onErrorContainer = m.onErrorContainer
    }

    /*!
        Writes the 29 roles of the current theme to Theme.color: the static
        palette for No theme, else a palette generated from the seed, and
        \l m2Roles in a Material 2 application whatever the theme. A no-op
        while nothing that matters changed; it runs when a key or
        \l materialVersion changes and once at start.
    */
    function applyColorTheme(force) {
        var t = _colorTheme
        var m2 = materialVersion === 2
        var key = m2 ? "m2" : t.themed ? (t.seed + "|" + t.accent + "|" + t.styleId) : "static"
        if (!force && key === _appliedColorKey)
            return
        _appliedColorKey = key
        var map = m2 ? m2Roles : staticPalette
        if (!m2 && t.themed) {
            var g = PaletteGenerator.generate(t.seed, t.accent, t.styleId)
            if (g.primary !== undefined)
                map = g
        }
        _setRoles(map)
    }

    on_ColorThemeChanged: applyColorTheme(false)
    onMaterialVersionChanged: applyColorTheme(false)
    Component.onCompleted: applyColorTheme(true)

    // the key values setColorTheme() writes (pure, so it can be tested)
    function _colorThemeValues(source, seed) {
        var src = (source === "preset" || source === "watchface") ? source : "static"
        return {
            source: src,
            seed: src === "preset" ? (_normalColor(seed) || colorDefaultSeed) : "",
            accent: "",
            style: ""
        }
    }

    /*!
        Settings > Display > Color theme: choose "static" (No theme), "watchface"
        (Match watch face) or "preset" with its seed (one of colorPresets). The
        source is written last, so the palette is generated once.
    */
    function setColorTheme(source, seed) {
        var v = _colorThemeValues(source, seed)
        _colorStyleSetting.value = v.style
        _colorAccentSetting.value = v.accent
        _colorSeedSetting.value = v.seed
        _colorSourceSetting.value = v.source
    }

    // the key values reportFaceColors() writes
    function _faceColorValues(primary, accent) {
        return { seed: _normalColor(primary), accent: _normalColor(accent) }
    }

    /*!
        The launcher calls this when the watch face (or its colours) change:
        the face's primary colour and optional accent as "#RRGGBB" (or "" for
        a face that reports none; Match watch face then uses Moonstone). The
        keys are only written when they differ.
    */
    function reportFaceColors(primary, accent) {
        var v = _faceColorValues(primary, accent)
        if (_faceAccentSetting.value !== v.accent)
            _faceAccentSetting.value = v.accent
        if (_faceSeedSetting.value !== v.seed)
            _faceSeedSetting.value = v.seed
    }

    /* ---- State alphas ---- */

    property QtObject alpha: QtObject {
        /*! Disabled content: onSurface at 0.38 (FilledTonalButtonTokens). */
        readonly property real disabledContent: 0.38
        /*! Disabled container: onSurface at 0.12. */
        readonly property real disabledContainer: 0.12
        /*! Pressed ripple of the content colour (RippleAlpha, RippleKt.java:16). */
        readonly property real pressed: 0.10
        readonly property real focus: 0.10
        readonly property real hover: 0.08
        readonly property real drag: 0.16
        /*! Secondary label on a filled button (FilledButtonTokens). */
        readonly property real secondaryOnFilled: 0.8
        /*! Secondary label on a checked switch row (SwitchButtonTokens). */
        readonly property real secondaryOnChecked: 0.9
        /*! A checked toggle row's gradient: primary at 32.5 % in the far corner
            (Wear Material 2 ToggleChip checkedEndBackgroundColor; the Wear OS 6
            emulator S18-b, S21, S23 fit 0.325 best). */
        readonly property real checkedGradient: 0.325
        /*! Slider unselected bar (SliderTokens). */
        readonly property real sliderUnselected: 0.3
        /*! Unselected page dots and the page indicator band (PageIndicator.kt). */
        readonly property real pageDotUnselected: 0.3
        readonly property real pageIndicatorBand: 0.85
        /*! Time text scrim (TimeTextKt.java:90). */
        readonly property real timeTextScrim: 0.85
    }

    /* ---- Shapes (ShapeTokens.java:11-17), px ---- */

    property QtObject shape: QtObject {
        readonly property real none: 0
        readonly property real extraSmall: theme.dp(4)
        readonly property real small: theme.dp(8)
        readonly property real medium: theme.dp(18)
        readonly property real large: theme.dp(26)
        readonly property real extraLarge: theme.dp(36)
        /*! Windows are cut to the screen circle (WearMixedTransitionHandler.java:75). */
        readonly property real window: Math.min(Screen.desktopAvailableWidth, Screen.desktopAvailableHeight + DeviceSpecs.flatTireHeight) / 2
        /*! CornerFull: a pill or circle of height \a h. */
        function full(h: real): real { return h / 2 }
        /*! A corner of \a r capped at a pill of height \a h (Compose clamps corners). */
        function clamp(r: real, h: real): real { return Math.min(r, h / 2) }
    }

    /* ---- Spacing (px) ---- */

    property QtObject space: QtObject {
        readonly property real xxs: theme.dp(2)   // time text outer padding (TimeTextDefaults.java:16)
        readonly property real xs: theme.dp(4)    // list item gap (ScalingLazyColumnKt.java:167)
        readonly property real s: theme.dp(6)     // icon to label; button vertical padding (ButtonDefaults.java:21,33)
        readonly property real m: theme.dp(8)     // sub-header bottom
        readonly property real l: theme.dp(12)    // header bottom; category top
        readonly property real xl: theme.dp(14)   // button and header horizontal padding
        readonly property real xxl: theme.dp(16)  // header top
    }

    /* ---- Component sizes (px) ---- */

    property QtObject size: QtObject {
        readonly property real button: theme.dp(52)            // FilledButtonTokens.java:7
        readonly property real listHeader: theme.dp(48)        // ListHeaderTokens
        readonly property real cardMin: theme.dp(64)           // CardTokens.kt
        readonly property real iconButton: theme.dp(52)        // IconButtonDefaults.java:18
        readonly property real iconButtonSmall: theme.dp(48)
        readonly property real iconButtonExtraSmall: theme.dp(32)
        readonly property real iconButtonLarge: theme.dp(60)
        readonly property real icon: theme.dp(26)              // FilledButtonTokens.java:31-33
        readonly property real iconSmall: theme.dp(24)         // settings_list_icon_size
        readonly property real iconLarge: theme.dp(32)
        readonly property real iconExtraLarge: theme.dp(36)
        readonly property real touchMin: theme.dp(48)

        // EdgeButton (EdgeButtonKt.java:147,274-276; ShapeHelper.java:28-31,52)
        readonly property real edgeButtonExtraSmall: theme.dp(46)
        readonly property real edgeButtonSmall: theme.dp(56)
        readonly property real edgeButtonMedium: theme.dp(70)
        readonly property real edgeButtonLarge: theme.dp(96)
        readonly property real edgeButton: edgeButtonSmall
        readonly property real edgeButtonBottomGap: theme.dp(3)
        readonly property real edgeButtonSideMargin: theme.dp(20)
        /*! Height of the outline ellipse for an edge button of height \a h px. */
        function edgeButtonOutlineHeight(h: real): real {
            return theme.dp(58) + 1.42 * (h - theme.dp(46))
        }

        // Switch: the Wear OS 6 emulator's small switch (S18-b, S20-b, S29-b,
        // S29-d): a 24 x 10 dp track without a border, a 14 dp thumb on and off
        readonly property real switchTrackWidth: theme.dp(24)
        readonly property real switchTrackHeight: theme.dp(10)
        readonly property real switchTrackBorder: 0
        readonly property real switchThumbOff: theme.dp(14)
        readonly property real switchThumbOn: theme.dp(14)
        // the CP3A tick stroke (no tick on the small switch)
        readonly property real switchTickStroke: theme.dp(2)

        // RadioButton (RadioButtonKt.java:348-352,423)
        readonly property real radio: theme.dp(20)
        readonly property real radioStroke: theme.dp(2)
        readonly property real radioDot: theme.dp(10)

        // Slider (SliderKt, SliderTokens)
        readonly property real slider: theme.dp(52)
        readonly property real sliderButtonWidth: theme.dp(48)
        readonly property real sliderSelectedBar: theme.dp(12)
        readonly property real sliderUnselectedBar: theme.dp(4)
        readonly property real sliderStepDot: theme.dp(4)

        // Scroll indicator (ScrollIndicatorDefaults.java:10-13)
        readonly property real scrollIndicatorEdgeGap: theme.dp(2)
        readonly property real scrollIndicatorLength: theme.dp(50)
        readonly property real scrollIndicatorWidth: theme.dp(5)
        readonly property real scrollIndicatorGap: theme.dp(3)
        readonly property real scrollThumbMin: 0.3
        readonly property real scrollThumbMax: 0.7
        // the system UI's indicator: 34 degrees of the track, caps included
        // (Wear OS 6 emulator S05, S11: -17 to +17 degrees at radius 183)
        readonly property real scrollIndicatorSweepSystem: 34

        // Page indicator (PageIndicator.kt)
        readonly property real pageDot: theme.dp(6)
        readonly property real pageDotSpacing: theme.dp(4)
        readonly property int pageDotsMax: 6
        readonly property real pageDotEndScale: 0.66
        readonly property real pageIndicatorBand: theme.dp(12)
        readonly property real pageIndicatorEdge: theme.dp(8)

        /*! TimeText sweep, degrees (TimeTextKt.java:130). */
        readonly property real timeTextSweep: 70
        /*!
            TimeText band from the screen edge: 3.5 dp, 4.5 dp in a Material 2
            application. Stock pads 2 dp (TimeTextDefaults.java:16), but
            Noto Sans draws its digits higher in the line than stock's font:
            2 dp put our digit tops at y 12, the emulator's are at y 15 in
            Settings (S16-S24) and y 16 in Clock, Contacts and Phone
            (S27-S31). Rendered rows (brightest pixel of each row): 3.5 dp
            gives 14: 37, 15: 198 as S20 (41, 198); in Material 2, 4 dp
            gave 15: 122, 16: 255 and 4.5 dp gives 15: 0, 16: 122, 17: 255
            as S27 (0, 209, 255). \l Application's \c timeTextMargin
            starts here.
        */
        readonly property real timeTextEdgeMargin: theme.dp(theme.materialVersion === 2 ? 4.5 : 3.5)
        /*! Status icon disc at the top centre. */
        readonly property real statusIcon: theme.dp(18)
        /*! Watch face complication bulb: 86 dp circle, 8 dp ring, 61 degree gap. */
        readonly property real complicationBulb: theme.dp(86)
        readonly property real complicationBulbRing: theme.dp(8)
        readonly property real complicationBulbGap: 61
        /*! App icon on a tile, 3 dp from the top. */
        readonly property real tileAppIcon: theme.dp(24)
        readonly property real tileAppIconTop: theme.dp(3)
    }

    /* ---- Round-screen margins: fractions of the screen ---- */

    property QtObject margin: QtObject {
        readonly property real _w: theme.screenWidthDp
        readonly property real _h: theme.screenHeightDp
        /*! Scaffold sides: ceil(5.2 % of the width in dp) (ScreenScaffoldKt.java:396). */
        readonly property real side: theme.dp(Math.ceil(0.052 * _w))
        /*! Scaffold top and bottom: ceil(10 % of the height in dp) (ScreenScaffoldKt.java:397). */
        readonly property real scaffoldVertical: theme.dp(Math.ceil(0.10 * _h))
        /*! Settings list (CustomDimensions.java:22-26). */
        readonly property real listTop: theme.dp(0.1664 * _h)
        readonly property real listBottom: theme.dp(0.3646 * _h)
        readonly property real listSide: theme.dp(0.052 * _w)
        readonly property real titleSide: theme.dp(0.12 * _w)
        readonly property real subtitleSide: theme.dp(0.0416 * _w)
        /*! Dialogs (AlertDialogDefaults.java:40-70). */
        readonly property real dialogTop: theme.dp(Math.ceil(0.10 * _h))
        readonly property real dialogTopWithIcon: theme.dp(Math.ceil(0.012 * _h))
        readonly property real dialogSide: theme.dp(Math.ceil(0.052 * _w))
        readonly property real dialogBottomNoEdgeButton: theme.dp(Math.ceil(0.3646 * _h))
        /*! App list top gap (app-launcher-03). */
        readonly property real launcherTop: theme.dp(0.13 * _h)
    }
}
