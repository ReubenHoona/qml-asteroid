// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R26-B (p-motion WO-M6, qml-asteroid half, what R23-D left: motion rows G6 and H5):
// - G6: stock animates every selection colour on COLOR_ANIMATION_SPEC, the slow effects spring 1.0/260
//   (SwitchButtonKt.java:330-331, RadioButtonKt.java:442-444), through Oklab (animateColorAsState). R23-D put the
//   rows' own colours on it; the controls' colours still changed with the thumb or at once:
//   - Switch: thumb and track colours (SwitchButtonKt$$ExternalSyntheticLambda4.java:26,46); only the thumb's slide
//     runs on the fast effects spring (SwitchButtonKt.java:144). Before: sRGB mixed with the thumb, in 177 ms.
//   - RadioButton: ring and dot colour (RadioButtonKt$$ExternalSyntheticLambda2.java:21); unselected, the dot also
//     fades with the progress (SelectionControlsKt.java:92-94, $$ExternalSyntheticLambda2.java:35-36). Before: the
//     colour at once, the dot opaque while it shrank.
//   - CheckboxButton (TalkBack's copy of androidx.wear.compose.material3): box and check mark colours, the check mark
//     from and to Transparent (CheckboxButtonKt$$ExternalSyntheticLambda10.java cases 0, 2); the outline at alpha
//     1 - progress and the filled box at alpha progress ($$ExternalSyntheticLambda7.java:58-59). Before: the fill
//     and the colours at once.
// - H5: the confirmations' text fades in on the fast effects spring (1.0/1400) after 100 ms, 150 ms for open on phone
//   (ConfirmationDialogKt.java:172-177, OpenOnPhoneDialogKt.java:277-292; animatedDelay 100 / 150). Before: a 267 ms
//   (0.2, 0, 0, 1) tween. The open-on-phone colours swap through Oklab (OpenOnPhoneDialogKt.java:308-309). The ring
//   (a linear tween over the duration - 500 ms, then the end springs) was already as stock: tst_dialogs test_24.
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R26Motion"
    when: windowShown
    visible: true
    width: 384
    height: 384

    function colorClose(a, b) {
        var A = Qt.color(a), B = Qt.color(b)
        return Math.abs(A.r - B.r) < 0.004 && Math.abs(A.g - B.g) < 0.004 && Math.abs(A.b - B.b) < 0.004
               && Math.abs(A.a - B.a) < 0.004
    }
    function sameColor(a, b, msg) {
        var A = Qt.color(a), B = Qt.color(b)
        verify(colorClose(A, B), msg + ": " + A + " != " + B + " (a " + A.a + " / " + B.a + ")")
    }
    function near(a, b, tol, msg) { verify(Math.abs(a - b) <= tol, msg + ": " + a + " != " + b + " (tol " + tol + ")") }
    function rgba(hex, a) { var c = Qt.color(hex); return Qt.rgba(c.r, c.g, c.b, a) }
    function copy(c) { return Qt.rgba(c.r, c.g, c.b, c.a) }

    // a spring's motion read in its own time (as tst_controls.qml, R13): a WearSpring with nothing to move,
    // started in the same turn as the motion and before it, is advanced first in every frame from the same start
    WearSpring { id: motionClock; stiffness: 1; dampingRatio: 1; visibilityThreshold: 1e-9 }
    function motionMs() {
        var v = motionClock.value, lo = 0, hi = 60
        for (var i = 0; i < 80; i++) {
            var t = (lo + hi) / 2
            if (1 - (1 + t) * Math.exp(-t) < v) lo = t; else hi = t
        }
        return Math.round((lo + hi) / 2 * 1000)
    }
    function springAt(k, ms) { var wt = Math.sqrt(k) * ms / 1000; return 1 - (1 + wt) * Math.exp(-wt) }
    // the QML animation timer (PauseAnimation's): ms since qmlClock.restart()
    property real clockMs: 0
    NumberAnimation { id: qmlClock; target: tc; property: "clockMs"; from: 0; to: 600000; duration: 600000 }

    Rectangle {
        x: 0; y: 0; width: 100; height: 60
        color: "#2F3036"
        Switch { id: sw; x: 20; y: 16 }
    }
    Column {
        x: 20; y: 80; width: 344
        RadioButton { id: radio; width: 344; text: "One" }
        CheckboxButton { id: check; width: 344; text: "Mon" }
    }
    Confirmation { id: conf }
    SignalSpy { id: confFinished; target: conf; signalName: "finished" }

    readonly property color offTrack: Qt.tint("#2F3036", rgba("#E8E7EE", 0.38))
    readonly property color onTrack: Qt.tint("#2F3036", rgba("#D4C7FF", 0.38))

    function switchAtRest(on) {
        sw.checked = on
        tryVerify(function () { return sw.progress === (on ? 1 : 0) && !sw.colorSpring.running }, 5000,
                  "the switch at rest " + (on ? "on" : "off"))
    }

    function test_1_switch_colours_on_the_slow_effects_spring() {
        verify(sw.colorSpring !== undefined, "the switch has a colour spring")
        compare(sw.colorSpring.stiffness, 260, "slow effects: stiffness 260")
        compare(sw.colorSpring.dampingRatio, 1, "damping 1")
        // every frame of the colours' run on the 1.0/260 spring in its own time (the thumb's own 1.0/1400 spring:
        // tst_q3sw test_1, tst_controls test_switch)
        var frames = []
        for (var attempt = 0; attempt < 5 && frames.length < 2; attempt++) {
            switchAtRest(false)
            var all = []
            var rec = function () {
                all.push({ ms: motionMs(), t: sw._colorT, thumb: copy(sw.thumbColor), track: copy(sw.trackColor) })
            }
            sw._colorTChanged.connect(rec)
            motionClock.snapTo(0)
            motionClock.animateTo(1, 0)
            sw.checked = true
            tryVerify(function () { return !sw.colorSpring.running && sw._colorT === 1 }, 5000, "the colours at rest")
            sw._colorTChanged.disconnect(rec)
            // (the run starts with the spring put back to 0 in the same turn: not a frame)
            frames = all.filter(function (f) { return f.ms > 0 })
        }
        verify(frames.length > 1, "a frame on the way (5 tries): " + JSON.stringify(frames))
        for (var i = 0; i < frames.length; i++) {
            var f = frames[i]
            if (i < frames.length - 1)
                near(f.t, springAt(260, f.ms), 1e-6, "the colours on the 1.0/260 spring at " + f.ms + " ms")
            else
                compare(f.t, 1, "the last frame at rest")
            sameColor(f.thumb, Motion.mixColor("#8B8B8F", "#D4C7FF", f.t), "thumb colour in Oklab at " + f.ms + " ms")
            sameColor(f.track, Qt.tint("#2F3036", Motion.mixColor(rgba("#E8E7EE", 0.38), rgba("#D4C7FF", 0.38), f.t)),
                      "track colour (translucent, in Oklab) over the fill at " + f.ms + " ms")
            // the thumb's spring rests at about 245 ms of its time, the colours' at about 550 ms
            if (f.ms >= 300 && f.ms < 450)
                verify(f.t < 0.999, "the colours still on their way after the thumb: " + JSON.stringify(f))
        }
        sameColor(sw.thumbColor, "#D4C7FF", "on thumb tertiary at rest")
        sameColor(sw.trackColor, onTrack, "on track at rest")
    }

    function test_2_switch_fill_at_once_disabled_on_the_spring() {
        switchAtRest(true)
        sw.containerColor = "transparent"
        verify(!sw.colorSpring.running, "the fill under the switch is not one of its colours")
        sameColor(sw.trackColor, rgba("#D4C7FF", 0.38), "translucent at once")
        sw.containerColor = "#2F3036"
        sameColor(sw.trackColor, onTrack, "over the fill at once")
        sw.enabled = false
        verify(sw.colorSpring.running, "disabled: the colours go on the spring")
        tryVerify(function () { return !sw.colorSpring.running }, 5000, "at rest")
        sameColor(sw.thumbColor, rgba("#E8E7EE", 0.12), "disabled thumb onSurface 12 %")
        sameColor(sw.trackColor, rgba("#E8E7EE", 0.12), "disabled track onSurface 12 %")
        sw.enabled = true
        tryVerify(function () { return !sw.colorSpring.running }, 5000, "at rest again")
        sameColor(sw.trackColor, onTrack, "enabled again")
        switchAtRest(false)
        sameColor(sw.trackColor, offTrack, "off track")
        sameColor(sw.thumbColor, "#8B8B8F", "off thumb")
    }

    function radioAtRest(on) {
        radio.checked = on
        tryVerify(function () { return radio.dotScale === (on ? 1 : 0) && !radio.colorSpring.running }, 5000,
                  "the radio at rest")
    }

    function test_3_radio_ring_and_dot_on_the_colour_spring() {
        radioAtRest(false)
        sameColor(radio.shownControlColor, "#A5A5AC", "ring outline at rest")
        radio.checked = true
        sameColor(radio.controlColor, "#DBE2F9", "the state's colour at once")
        tryVerify(function () { return radio._colorT > 0.05 }, 1000, "under way")
        var t = radio._colorT
        verify(t < 1, "in the middle of the spring: " + t)
        // read together in one turn
        sameColor(radio.shownControlColor, Motion.mixColor("#A5A5AC", "#DBE2F9", radio._colorT), "on the colour spring")
        sameColor(radio._ring.border.color, radio.shownControlColor, "the ring drawn in it")
        sameColor(radio._dot.color, radio.shownControlColor, "the dot drawn in it")
        sameColor(radio.containerColor, Motion.mixColor("#2F3036", "#404759", radio._colorT), "with the row's colours")
        tryVerify(function () { return !radio.colorSpring.running }, 3000, "settles")
        sameColor(radio.shownControlColor, "#DBE2F9", "primary at rest")
        sameColor(radio._ring.border.color, "#DBE2F9", "ring primary")
    }

    function test_4_radio_dot_fades_out_with_its_scale() {
        radioAtRest(true)
        compare(radio._dot.opacity, 1, "opaque at rest")
        var frames = []
        var rec = function () { frames.push({ s: radio.dotScale, o: radio._dot.opacity }) }
        radio.dotScaleChanged.connect(rec)
        radio.checked = false
        tryCompare(radio, "dotScale", 0, 5000, "gone")
        radio.dotScaleChanged.disconnect(rec)
        verify(frames.length > 0, "frames")
        for (var i = 0; i < frames.length; i++)
            near(frames[i].o, frames[i].s, 1e-9, "unselected: the dot's alpha follows its progress")
        verify(!radio._dot.visible, "hidden at 0")
        frames = []
        radio.dotScaleChanged.connect(rec)
        radio.checked = true
        tryCompare(radio, "dotScale", 1, 5000, "grown")
        radio.dotScaleChanged.disconnect(rec)
        verify(frames.length > 0, "frames")
        for (i = 0; i < frames.length; i++)
            compare(frames[i].o, 1, "selected: the dot grows opaque")
        tryVerify(function () { return !radio.colorSpring.running }, 3000, "settles")
    }

    function checkAtRest(on) {
        check.checked = on
        tryVerify(function () { return check.progress === (on ? 1 : 0) && !check.colorSpring.running }, 5000,
                  "the checkbox at rest")
    }

    function test_5_checkbox_cross_fade_and_colours() {
        checkAtRest(false)
        compare(check._boxOutline.opacity, 1, "the outline")
        compare(check._boxFill.opacity, 0, "no fill")
        sameColor(check.shownBoxColor, "#A5A5AC", "outline colour")
        compare(Qt.color(check.shownCheckColor).a, 0, "no check mark colour unchecked (stock: Transparent)")
        var frames = []
        var rec = function () { frames.push({ p: check.progress, oo: check._boxOutline.opacity, fo: check._boxFill.opacity }) }
        check.progressChanged.connect(rec)
        check.checked = true
        sameColor(check.boxColor, "#DBE2F9", "the state's box colour at once")
        tryVerify(function () { return check._colorT > 0.05 }, 1000, "under way")
        if (check._colorT < 1) {
            sameColor(check.shownBoxColor, Motion.mixColor("#A5A5AC", "#DBE2F9", check._colorT), "box on the colour spring")
            sameColor(check.shownCheckColor, Motion.mixColor(Qt.rgba(0, 0, 0, 0), "#404759", check._colorT),
                      "check mark from transparent on the colour spring")
            sameColor(check._boxFill.color, check.shownBoxColor, "the fill drawn in it")
            sameColor(check._boxOutline.border.color, check.shownBoxColor, "the outline drawn in it")
        }
        tryVerify(function () { return check.progress === 1 && !check.colorSpring.running }, 5000, "at rest")
        check.progressChanged.disconnect(rec)
        verify(frames.length > 0, "frames")
        for (var i = 0; i < frames.length; i++) {
            near(frames[i].oo, 1 - frames[i].p, 1e-9, "the outline at 1 - progress")
            near(frames[i].fo, frames[i].p, 1e-9, "the fill at progress")
        }
        compare(check._boxOutline.opacity, 0, "no outline checked")
        compare(check._boxFill.opacity, 1, "filled")
        sameColor(check.shownBoxColor, "#DBE2F9", "primary box")
        sameColor(check.shownCheckColor, "#404759", "primaryContainer check mark")
        checkAtRest(false)
        compare(Qt.color(check.shownCheckColor).a, 0, "transparent again")
        compare(check._boxOutline.opacity, 1, "the outline again")
    }

    function confClosed() {
        conf.close()
        tryVerify(function () { return !conf.visible }, 3000, "closed")
    }

    function test_6_text_on_the_fast_effects_spring() {
        verify(conf.textSpring !== undefined, "a text spring")
        compare(conf.textSpring.stiffness, 1400, "fast effects: stiffness 1400")
        compare(conf.textSpring.dampingRatio, 1, "damping 1")
        compare(conf.textSpring.visibilityThreshold, 0.01, "Animatable's default visibility threshold")
        var kinds = [["success", 100], ["failure", 100], ["openOnPhone", 150]]
        for (var k = 0; k < kinds.length; k++) {
            confClosed()
            var first = -1, onSpring = true, seen = 0
            var rec = function () {
                if (conf._textAlpha > 0 && first < 0)
                    first = tc.clockMs
                if (conf._textAlpha > 0 && conf._textAlpha < 1) {
                    seen++
                    onSpring = onSpring && conf.textSpring.running && Math.abs(conf.textSpring.value - conf._textAlpha) < 1e-9
                }
            }
            conf._textAlphaChanged.connect(rec)
            qmlClock.restart()
            conf.show("Sent", kinds[k][0])
            compare(conf._textAlpha, 0, kinds[k][0] + ": no text at first")
            tryCompare(conf, "_textAlpha", 1, 3000, kinds[k][0] + ": the text in")
            conf._textAlphaChanged.disconnect(rec)
            verify(first >= kinds[k][1], kinds[k][0] + ": not before " + kinds[k][1] + " ms: " + first)
            verify(onSpring, kinds[k][0] + ": the alpha is the spring's value on the way (" + seen + " frames)")
            verify(!conf.textSpring.running, kinds[k][0] + ": at rest")
            compare(conf.curvedText.opacity, 1, kinds[k][0] + ": the text drawn at 1")
        }
        confClosed()
    }

    function test_7_open_on_phone_colours_swap_through_oklab() {
        confClosed()
        conf.showOpenOnPhone()
        var a = "#404759", b = "#D9E0F7"
        var srgbMid = Qt.rgba((0x40 + 0xD9) / 510, (0x47 + 0xE0) / 510, (0x59 + 0xF7) / 510, 1)
        verify(!colorClose(Motion.mixColor(a, b, 0.5), srgbMid), "the Oklab midpoint is not the sRGB one")
        conf.endEffectsSpring.stop()
        conf._end = 0.5
        sameColor(conf.container.color, Motion.mixColor(a, b, 0.5), "container halfway in Oklab")
        sameColor(conf.glyph.color, Motion.mixColor(b, a, 0.5), "phone halfway in Oklab")
        conf._end = 0
        sameColor(conf.container.color, a, "primaryContainer")
        confClosed()
    }
}
