// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R23-D (p-motion WO-M6, qml-asteroid half; motion rows G6 and H4):
// - G6: the selection rows' colours (RadioButton, CheckboxButton, SwitchButton: container, label, second line,
//   icon) on stock's slow effects spring, 1.0/260 (COLOR_ANIMATION_SPEC = slowEffectsSpec, SwitchButtonKt.java:
//   329-331, RadioButtonKt.java:443-445; MotionSchemeKt$$ExternalSyntheticLambda0.java:18), through Oklab as
//   Compose's animateColorAsState (ColorVectorConverterKt$ColorToVector$1$1.java:15); a change in the middle keeps
//   the colours' speed. (Before: a 412 ms ColorAnimation in sRGB on the container and label only.)
// - H4: the failure confirmation as stock's (SysUI evn.e -> bej.java:381-405, evf.java:105-146, evn.java:12-18):
//   the container starts 8 px to the left, is 15 px to the left at 150 ms and comes back on spring(0.5, 350).
//   (Before: from 0, -8 and -15 in 50 ms tweens, back on 0.5/1400.)
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R23Motion"
    when: windowShown
    visible: true
    width: 384
    height: 384

    function sameColor(a, b, msg) {
        var A = Qt.color(a), B = Qt.color(b)
        verify(Math.abs(A.r - B.r) < 0.004 && Math.abs(A.g - B.g) < 0.004 && Math.abs(A.b - B.b) < 0.004
               && Math.abs(A.a - B.a) < 0.004, msg + ": " + A + " != " + B)
    }
    function rgb(r, g, b) { return Qt.rgba(r / 255, g / 255, b / 255, 1) }

    Column {
        id: rows
        width: 344
        x: 20
        RadioButton { id: radio; width: 344; text: "One" }
        CheckboxButton { id: check; width: 344; text: "Mon" }
        SwitchButton { id: sw; width: 344; text: "Wi-Fi"; secondaryText: "On" }
    }
    Confirmation { id: conf }
    SignalSpy { id: confFinished; target: conf; signalName: "finished" }

    function test_1_mix_in_oklab() {
        verify(typeof Motion.mixColor === "function", "Motion.mixColor")
        // Oklab midpoints (L, a, b halfway; worked out from Ottosson's matrices)
        sameColor(Motion.mixColor("#000000", "#ffffff", 0.5), rgb(99.09, 99.09, 99.09), "black-white: L 0.5, not #808080")
        sameColor(Motion.mixColor("#2f3036", "#404759", 0.5), rgb(55.42, 59.35, 71.19), "surfaceContainer-primaryContainer")
        sameColor(Motion.mixColor("#ff0000", "#0000ff", 0.5), rgb(140.36, 83.03, 162.31), "red-blue")
        sameColor(Motion.mixColor("#2f3036", "#404759", 1), "#404759", "the target itself at 1")
        sameColor(Motion.mixColor("#2f3036", "#404759", 0), "#2f3036", "the start itself at 0")
        sameColor(Motion.mixColor(Qt.rgba(1, 1, 1, 0), Qt.rgba(1, 1, 1, 1), 0.5), Qt.rgba(1, 1, 1, 0.5), "alpha halfway")
    }

    function test_2_rows_on_the_slow_effects_spring() {
        var list = [radio, check, sw]
        for (var i = 0; i < list.length; i++) {
            var r = list[i]
            verify(r.colorSpring !== undefined, "a colour spring")
            compare(r.colorSpring.stiffness, 260, "slow effects: stiffness 260")
            compare(r.colorSpring.dampingRatio, 1, "damping 1")
            compare(r.colorDuration, 412, "colorDuration kept (412 ms)")
        }
    }

    function test_3_radio_colours_follow_the_spring() {
        radio.checked = false
        wait(700)
        sameColor(radio.containerColor, "#2F3036", "unselected surfaceContainer")
        radio.checked = true
        tryVerify(function() { return radio.colorSpring.value > 0.05 }, 1000, "under way")
        var t = radio.colorSpring.value
        verify(t > 0 && t < 1, "in the middle of the spring: " + t)
        // the shown colour is the Oklab mix at the spring's value (read together)
        sameColor(radio.containerColor, Motion.mixColor("#2F3036", "#404759", radio._colorT), "container on the spring")
        sameColor(radio.contentColor, Motion.mixColor("#E8E7EE", "#D9E0F7", radio._colorT), "label on the spring")
        tryVerify(function() { return !radio.colorSpring.running }, 3000, "the spring settles")
        sameColor(radio.containerColor, "#404759", "primaryContainer at rest")
        sameColor(radio.contentColor, "#D9E0F7", "onPrimaryContainer at rest")
        compare(radio._colorT, 1, "the spring ends on its target")
        sameColor(radio.iconColor, "#DBE2F9", "icon primary")
    }

    function test_4_reversal_keeps_its_speed() {
        check.checked = false
        wait(700)
        check.checked = true
        tryVerify(function() { return check.colorSpring.value > 0.1 && check.colorSpring.value < 0.6 }, 1000,
                  "on its way to checked")
        verify(check.colorSpring.running && check.colorSpring.velocity > 0, "moving: " + check.colorSpring.velocity)
        check.checked = false
        // the colours keep going the way they went for a moment (Compose keeps each channel's speed): seen from
        // the new run, the speed is backwards
        verify(check.colorSpring.velocity < 0, "the speed kept: " + check.colorSpring.velocity)
        tryVerify(function() { return !check.colorSpring.running }, 3000, "settles")
        sameColor(check.containerColor, "#2F3036", "back to surfaceContainer")
    }

    function test_5_switch_row_disabled() {
        // the switch row's colours do not depend on checked (its gradient does, on its own spring): enabled
        sw.enabled = true
        wait(700)
        sw.enabled = false
        verify(sw.colorSpring.running, "the label and second line go dim on the spring")
        tryVerify(function() { return !sw.colorSpring.running }, 3000, "settles")
        sameColor(sw.secondaryContentColor, Theme.color.disabledContentFlat, "disabled second line")
        sameColor(sw.contentColor, Theme.color.disabledContentFlat, "disabled label")
        sw.enabled = true
        tryVerify(function() { return !sw.colorSpring.running }, 3000, "settles back")
        sameColor(sw.secondaryContentColor, "#DBE2F9", "second line primary again")
    }

    function test_6_failure_shake() {
        var seen = []
        var t0 = Date.now()
        var watch = function() { seen.push({ t: Date.now() - t0, x: conf._shakeX }) }
        conf._shakeXChanged.connect(watch)
        conf.show("Not sent", false)
        compare(conf._shakeX, -8, "the container starts 8 px to the left")
        wait(80)
        compare(conf._shakeX, -8, "and stays there until 150 ms")
        tryVerify(function() { return seen.length > 0 && seen[seen.length - 1].x > 0.5 }, 2000, "swings past 0")
        tryVerify(function() { return !conf.shakeSpring.running }, 3000, "settles")
        conf._shakeXChanged.disconnect(watch)
        compare(conf._shakeX, 0, "at rest at 0")
        compare(conf.shakeSpring.stiffness, 350, "spring(0.5, 350): stiffness")
        compare(conf.shakeSpring.dampingRatio, 0.5, "damping 0.5")
        // -15 at 150 ms (a step of no duration), then the spring: from -15 at rest, 0.5/350 first crosses 0 after
        // 129 ms (0.5/1400 would after 65 ms)
        var at15 = -1, cross = -1
        for (var i = 0; i < seen.length; i++) {
            if (at15 < 0 && seen[i].x <= -14.99)
                at15 = seen[i].t
            if (at15 >= 0 && cross < 0 && seen[i].x >= 0)
                cross = seen[i].t
        }
        verify(at15 >= 140, "-15 px no sooner than 150 ms: " + at15)
        for (i = 0; i < seen.length && seen[i].t < at15; i++)
            verify(seen[i].x === -8, "-8 until then, no tween in between: " + seen[i].x + " at " + seen[i].t)
        verify(cross - at15 >= 110, "back across 0 on the 350 spring: " + (cross - at15) + " ms")
        conf.close()
        confFinished.wait(3000)
    }
}
