/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

pragma Singleton

import QtQuick
import Nemo.Configuration

/*!
    \qmltype Motion
    \inqmlmodule org.asteroid.controls

    \brief The Wear OS (Material 3, CP3A) motion tokens: springs, easings,
    durations and the named transitions of the system.

    Every CP3A transition is a spring. Run them with \l WearSpring (a
    velocity-aware damped spring), for example:

    \qml
    WearSpring {
        target: page; property: "x"
        to: shown ? 0 : page.width
        stiffness: Motion.standard.defaultSpatial.stiffness
        dampingRatio: Motion.standard.defaultSpatial.dampingRatio
    }
    \endqml

    Where a spring cannot be used, \c{Motion.springEasing} over
    \c{Motion.springDuration(stiffness)} follows a critically damped spring
    within about 1 %.

    Accessibility > Reduce animations (\c{/org/asteroidos/a11y/reduce-motion})
    sets \l animationScale to 0: springs land at once, durations from
    \l duration() are 0 and list edges stop scaling. Otherwise Developer
    options > Animator duration scale
    (\c{/org/asteroidos/developer/animator-duration-scale}) is the scale.

    Stock has two more scales, read here for the parts that are windows in
    stock: Window animation scale (\l windowScale: a window's own enter and
    exit, such as the input method's, \l windowDuration()) and Transition
    animation scale (\l transitionScale: the system's task transitions, the
    launcher's app open and close, \l transitionDuration()). Reduce
    animations sets both to 0 as well.
*/
QtObject {
    id: motion

    /* ---- Spring scheme (Wear Compose Material 3 MotionScheme) ---- */

    function _spring(k, z) { return { stiffness: k, dampingRatio: z } }

    /*!
        The standard scheme (LocalMotionScheme default): spatial and effects
        springs, damping 1.0, stiffness fast 1400, default 500, slow 260
        (Settings MotionSchemeKt$$ExternalSyntheticLambda0.java:13-18).
    */
    readonly property var standard: ({
        fastSpatial: _spring(1400, 1.0),
        defaultSpatial: _spring(500, 1.0),
        slowSpatial: _spring(260, 1.0),
        fastEffects: _spring(1400, 1.0),
        defaultEffects: _spring(500, 1.0),
        slowEffects: _spring(260, 1.0)
    })
    /*!
        The expressive scheme: spatial fast 800/0.7, default 350/0.75, slow
        200/0.8 (androidx MotionScheme.kt, values-watch integers.xml);
        effects as the standard scheme.
    */
    readonly property var expressive: ({
        fastSpatial: _spring(800, 0.7),
        defaultSpatial: _spring(350, 0.75),
        slowSpatial: _spring(200, 0.8),
        fastEffects: _spring(1400, 1.0),
        defaultEffects: _spring(500, 1.0),
        slowEffects: _spring(260, 1.0)
    })

    /*!
        A spring \a pct percent faster: stiffness x (1 + pct / 100)^2
        (AnimationSpecUtilsKt.java:115-125, faster()).
    */
    function faster(spring, pct) {
        var f = 1 + pct / 100
        return _spring(spring.stiffness * f * f, spring.dampingRatio)
    }

    /* ---- Easings for the few tweens (MotionTokens.java:16-41) ---- */

    readonly property var easing: ({
        standard: [0.2, 0, 0, 1, 1, 1],
        standardAccelerate: [0.3, 0, 1, 1, 1, 1],
        standardDecelerate: [0, 0, 0, 1, 1, 1],
        emphasizedAccelerate: [0.3, 0, 0.8, 0.15, 1, 1],
        emphasizedDecelerate: [0.05, 0.7, 0.1, 1, 1, 1],
        legacy: [0.4, 0, 0.2, 1, 1, 1],
        legacyAccelerate: [0.4, 0, 1, 1, 1, 1],
        linearOutSlowIn: [0, 0, 0.2, 1, 1, 1]
    })

    /*! Shell durations in ms (TransitionAnimationController.java:20-36). */
    readonly property var durations: ({
        short1: 50, short2: 100, short3: 150, short4: 200,
        medium1: 250, medium2: 300, medium3: 350, medium4: 400
    })

    /*!
        Qt fallback where a WearSpring cannot run: this BezierSpline over
        \l springDuration() follows a critically damped spring within 1.1 %
        (controls-components audit 2.0).
    */
    readonly property var springEasing: [0.25, 0.2, 0.15, 0.95, 1, 1]

    /*!
        Seconds-to-ms time for a critically damped spring of \a stiffness to
        cover \a fraction of a step from rest (default 0.99: 6.64 / sqrt(k) s),
        scaled by \l animationScale.
    */
    function springDuration(stiffness, fraction) {
        var f = fraction === undefined ? 0.99 : fraction
        // (1 + w t) e^(-w t) = 1 - f, solved for w t
        var lo = 0, hi = 50
        for (var i = 0; i < 60; i++) {
            var m = (lo + hi) / 2
            if ((1 + m) * Math.exp(-m) > 1 - f) lo = m; else hi = m
        }
        return Math.round(1000 * lo / Math.sqrt(stiffness)) * animationScale
    }

    /* ---- Colours on a spring (R23-D, p-motion WO-M6, motion row G6) ---- */

    function _lin(c) { return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4) }
    function _gam(c) { return c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055 }
    function _clamp(v) { return v < 0 ? 0 : v > 1 ? 1 : v }
    /*! \a c as Oklab [L, a, b, alpha] (from linear sRGB). */
    function toOklab(c) {
        if (typeof c === "string")
            c = Qt.color(c)
        var r = _lin(c.r), g = _lin(c.g), b = _lin(c.b)
        var l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b)
        var m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b)
        var s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b)
        return [0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
                1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
                0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
                c.a]
    }
    /*! The sRGB colour of Oklab [L, a, b, alpha], clamped. */
    function fromOklab(v) {
        var l = v[0] + 0.3963377774 * v[1] + 0.2158037573 * v[2]
        var m = v[0] - 0.1055613458 * v[1] - 0.0638541728 * v[2]
        var s = v[0] - 0.0894841775 * v[1] - 1.2914855480 * v[2]
        l = l * l * l; m = m * m * m; s = s * s * s
        return Qt.rgba(_clamp(_gam(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s)),
                       _clamp(_gam(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s)),
                       _clamp(_gam(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)),
                       _clamp(v[3]))
    }
    /*!
        \a a mixed with \a b at \a t through Oklab, as Compose animates a
        colour (animateColorAsState: ColorVectorConverterKt$ColorToVector$1$1.java:15,
        L, a, b and alpha each on the spring, back to sRGB clamped); \a a
        itself at 0 and \a b itself from 1 on. A spring may take \a t past 1
        (or below 0) for a moment: the colour then goes past \a b.
    */
    function mixColor(a, b, t) {
        if (t === 0)
            return a
        if (t === 1)
            return b
        var A = toOklab(a), B = toOklab(b)
        return fromOklab([A[0] + (B[0] - A[0]) * t, A[1] + (B[1] - A[1]) * t,
                          A[2] + (B[2] - A[2]) * t, A[3] + (B[3] - A[3]) * t])
    }
    /*!
        Copies of the colours in \a list: a colour read from a property is a
        reference to it in Qt 6 (it reads the property again when used), so a
        colour spring keeps copies of where its colours started and go.
    */
    function colorList(list) {
        var out = []
        for (var i = 0; i < list.length; i++) {
            var c = typeof list[i] === "string" ? Qt.color(list[i]) : list[i]
            out.push(Qt.rgba(c.r, c.g, c.b, c.a))
        }
        return out
    }
    /*!
        A colour spring whose targets change in the middle (the colours from
        \a fromColors to \a toColors at \a velocity progress per second, now
        at \a shownColors, to go to \a newColors): the speed the new run keeps,
        the old motion projected on the new one in Oklab (Compose keeps each
        channel's speed); 0 from rest.
    */
    function colorRetargetVelocity(fromColors, toColors, shownColors, newColors, velocity) {
        if (!velocity || !fromColors || !toColors)
            return 0
        var dot = 0, len = 0
        for (var i = 0; i < newColors.length; i++) {
            var f = toOklab(fromColors[i]), t = toOklab(toColors[i])
            var s = toOklab(shownColors[i]), n = toOklab(newColors[i])
            for (var k = 0; k < 4; k++) {
                dot += (t[k] - f[k]) * velocity * (n[k] - s[k])
                len += (n[k] - s[k]) * (n[k] - s[k])
            }
        }
        return len > 1e-12 ? dot / len : 0
    }

    /*!
        Shell transitions run their spring on 0..100 and skip to the end at
        98 % (TransitionAnimationController.java:81-95, 246-254).
    */
    readonly property real shellStopAtFraction: 0.98
    readonly property real shellMinVisibleChange: 0.39

    /* ---- Reduce animations ---- */

    property ConfigurationValue _reduceMotion: ConfigurationValue {
        key: "/org/asteroidos/a11y/reduce-motion"
        defaultValue: false
    }
    /*! Accessibility > Reduce animations is on. */
    readonly property bool reduceMotion: _reduceMotion.value === true
    /* C-19: Developer options > Animator duration scale (stock animator_duration_scale: Animation off, .5x, 1x,
       1.5x, 2x, 5x, 10x; 1x by default; Settings puts it back to 1 when developer options go off) */
    property ConfigurationValue _animatorScale: ConfigurationValue {
        key: "/org/asteroidos/developer/animator-duration-scale"
        defaultValue: 1
    }
    /*! Developer options > Animator duration scale: 0 (off) to 10, 1 when unset or not a number. */
    readonly property real animatorScale: scaleFor(false, _animatorScale.value)
    /*! The scale for Reduce animations \a reduce and the developer setting \a setting. */
    function scaleFor(reduce, setting) {
        if (reduce === true)
            return 0
        var f = Number(setting)
        if (setting === undefined || setting === null || setting === "" || !isFinite(f) || f < 0)
            return 1
        return Math.min(10, f)
    }
    /*! 0 with Reduce animations (stock sets the animator scale to 0), else the animator duration scale (1 unless
        Developer options change it). */
    readonly property real animationScale: scaleFor(reduceMotion, _animatorScale.value)
    /*! A tween duration in ms with the animation scale applied. */
    function duration(ms) { return ms * animationScale }

    /* R7 C-19: Developer options > Window animation scale and Transition animation scale (stock
       window_animation_scale and transition_animation_scale: the same entries, 1x by default, back to 1 when
       developer options go off). Stock scales a window's own animation (WindowStateAnimator: the input method,
       dialogs and toasts drawn as windows) with the first, and the task transitions of the shell with the second */
    property ConfigurationValue _windowScale: ConfigurationValue {
        key: "/org/asteroidos/developer/window-animation-scale"
        defaultValue: 1
    }
    property ConfigurationValue _transitionScale: ConfigurationValue {
        key: "/org/asteroidos/developer/transition-animation-scale"
        defaultValue: 1
    }
    /*! Developer options > Window animation scale: 0 (off) to 10, 1 unless set; 0 with Reduce animations. */
    readonly property real windowScale: scaleFor(reduceMotion, _windowScale.value)
    /*! Developer options > Transition animation scale: 0 (off) to 10, 1 unless set; 0 with Reduce animations. */
    readonly property real transitionScale: scaleFor(reduceMotion, _transitionScale.value)
    /*! A window animation's duration in ms (a window's own enter or exit) with \l windowScale applied. */
    function windowDuration(ms) { return ms * windowScale }
    /*! A task transition's duration in ms with \l transitionScale applied. */
    function transitionDuration(ms) { return ms * transitionScale }

    /* ---- Named transitions ---- */

    /*!
        Compose push (PredictiveBackNavHostKt.java:133-146): the new screen
        from +W/2 on 0.8/300, scale 0.8 -> 1 on 1.0/500, fade in on
        1.0/1500; the old one to scale 0.85 on 1.0/150, to -W/2 on 0.8/200,
        to alpha 0.6 on 1.0/1400.
        The Wear OS 6 emulator pushes the same way (Settings > Display,
        recorded at 1x, V12): the new page is scaled about the centre,
        0.86, 0.89, 0.92, 0.94, 0.95, 0.97, 0.98 at 48 to 151 ms (this
        spring: 0.86, 0.89, 0.91, 0.93, 0.95, 0.96, 0.97), and the old page
        slides left, shrinks and dims (-56 px, 0.92, 0.55 at 100 ms).
    */
    readonly property var push: ({
        enterOffset: 0.5, enterScale: 0.8, exitOffset: -0.5, exitScale: 0.85, exitAlpha: 0.6,
        enterX: _spring(300, 0.8), enterScaleSpring: _spring(500, 1.0), enterAlpha: _spring(1500, 1.0),
        exitScaleSpring: _spring(150, 1.0), exitX: _spring(200, 0.8), exitAlphaSpring: _spring(1400, 1.0)
    })
    /*!
        Compose pop, linear in the back progress p
        (PredictiveBackNavHostKt.java:147-161): the current screen x = W p,
        scale 1 -> 0.8; the previous one x = -W/2 (1 - p), scale 0.8 -> 1,
        alpha 0.5 -> 1; commit and cancel on 1.0/1500.
        The emulator's pop (V12) also shrinks the top page (0.88 by the
        time it is 100 to 120 px to the right) and brings the page below
        in from the left, dimmed.
    */
    readonly property var inAppBack: ({
        topScale: 0.8, belowOffset: -0.5, belowScale: 0.8, belowAlpha: 0.5,
        settle: _spring(1500, 1.0)
    })
    /*!
        The system back gesture (SwipeBackGestureHandler.java:96-149,
        WearGestureInterceptionDetector): starts past 2 x 8 dp with
        |dy| < |dx|, anywhere; armed past 0.33 W; on release 500 dp/s goes,
        -500 dp/s cancels, else past lerp(0.33, 0.10, v / 500 dp/s) W;
        velocity capped at 8000 dp/s; progress dx / W smoothed by 1.0/1500;
        the threshold haptic at most every 100 ms.
    */
    readonly property var backGesture: ({
        touchSlopDp: 8, decideSlops: 2, commitFraction: 0.33, minCommitFraction: 0.10,
        minVelocityDp: 500, maxVelocityDp: 8000, progress: _spring(1500, 1.0),
        hapticIntervalMs: 100
    })
    /*!
        Stock's back decision for a swipe of \a dx px released at
        \a velocity px/s, whose last move was \a lastDx px, on a screen
        \a width px wide with \a dpPx px per dp (2 on the Pixel Watch 2).
        The same rule as BackSwipeArea.shouldCommit().
    */
    function backShouldCommit(dx, velocity, lastDx, width, dpPx) {
        var vmin = backGesture.minVelocityDp * (dpPx === undefined ? 2 : dpPx)
        if (velocity >= vmin) return true
        if (velocity <= -vmin) return false
        var f = Math.max(0, Math.min(1, velocity / vmin))
        var t = width * (backGesture.commitFraction
                         + (backGesture.minCommitFraction - backGesture.commitFraction) * f)
        return dx > t && lastDx >= 0
    }
    /*!
        IconButton and TextButton press morph (IconButtonKt.java:207): circle
        to Theme.shape.small on fastSpatial.faster(200) = 1.0/12600, back on
        slowSpatial = 1.0/260. Rows and chips: ripple only.
    */
    readonly property var pressMorph: ({
        press: _spring(12600, 1.0), release: _spring(260, 1.0)
    })

    /* ---- Lists ---- */

    /*!
        Touch fling (ScrollPhysics): Android spline decay, friction 0.015,
        at most 2750 dp/s; stretch overscroll (EdgeEffect TYPE_STRETCH)
        damping 0.98, natural frequency 24.657 rad/s, intensity 0.016,
        distance affected 0.33, absorb x 13.
    */
    readonly property var list: ({
        friction: 0.015, maxFlingDp: 2750,
        stretchIntensity: 0.016, stretchDistanceAffected: 0.33,
        stretchNaturalFrequency: 24.657, stretchDampingRatio: 0.98, absorbAdjustment: 13,
        edgeScale: 0.7, edgeAlpha: 0.5, edgeContentAlpha: 0.5, edgeEasing: [0.3, 0, 0.7, 1],
        streamEdgeScale: 0.6, streamEdgeEasing: [0, 0, 0.6, 1],
        crownSmoothing: _spring(1500, 1.0)
    })
}
