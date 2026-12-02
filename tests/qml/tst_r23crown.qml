// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R23-D (p-motion WO-M5, motion row D12): the crown between two snaps, as stock's
// HighResSnapRotaryScrollableBehavior (the Material 3 Picker on the Pixel Watch's high-resolution crown):
// - while no snap runs, the crown moves the content part of the way towards the next item: a distance that
//   resists as it nears the threshold, distance += px * (1 - CubicBezier(0, 0, 0.5, 1)(|distance| / threshold)),
//   the content following distance / 3 (HighResSnapRotaryScrollableBehavior.java:84-86, 108-114;
//   scrollDistanceDivider = lerp(3, 5, 0) = 3, PickerKt.java:264, 306);
// - 100 ms after the last crown event that stepped nothing (snapDelay 100, PickerKt.java:310) the content goes
//   to the closest item over 100 ms, FastOutSlowIn (RotarySnapHandler$snapToClosestItem$2.java:74);
// - an event that crosses the threshold steps as before (R6 K-08, tst_r6k08).
// Under the image's crown (crown-fast, 24 counts per detent from its dconf database) a picker column moves
// 80 / 24 px a count: half a detent (12 counts, 40 px, threshold 80 px) creeps 40 / 3 = 13.3 px.
// The plain snapping list without the opt-in keeps the user's crown (one item per detent, nothing between).
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R23Crown"
    when: windowShown
    visible: true
    width: 384
    height: 384

    property var made: []
    function make(c) {
        var o = c.createObject(tc)
        made.push(o)
        return o
    }
    function cleanup() {
        for (var i = 0; i < made.length; i++)
            made[i].destroy()
        made = []
        rec.target = null
        wait(350)
    }
    // n counts forward (towards the end; negative: back), one wheel event in the middle of the window
    function crown(n) {
        mouseWheel(tc, 192, 192, 0, -120 * n)
    }

    // every content position the view takes, with its time (ms since the first crown event)
    QtObject {
        id: rec
        property var target: null
        property real rest: 0
        property real t0: 0
        property var samples: []
        property real peak: 0          // the largest distance from rest
        property real peakAt: -1
        function start(view) {
            target = view
            rest = view.contentY
            samples = []
            peak = 0
            peakAt = -1
            t0 = Date.now()
        }
        function note(y) {
            var t = Date.now() - t0
            samples.push({ t: t, d: y - rest })
            if (Math.abs(y - rest) > Math.abs(peak)) {
                peak = y - rest
                peakAt = t
            }
        }
        // the first time after the peak the content is back within 0.5 px of rest
        function backAt() {
            for (var i = 0; i < samples.length; i++)
                if (samples[i].t > peakAt && Math.abs(samples[i].d) < 0.5)
                    return samples[i].t
            return -1
        }
        // the first time after the peak the content moves back towards rest by more than 0.5 px
        function returnStartsAt() {
            for (var i = 0; i < samples.length; i++)
                if (samples[i].t > peakAt && Math.abs(samples[i].d) < Math.abs(peak) - 0.5)
                    return samples[i].t
            return -1
        }
    }
    Connections {
        target: rec.target
        ignoreUnknownSignals: true
        function onContentYChanged() { rec.note(rec.target.contentY) }
    }

    Component {
        id: pickerComp
        Picker {
            width: 384
            height: 384
            count: 60
            selectedOption: 30
        }
    }
    // a snapping list (no highlight range) that opts in to stock's snap: it glides to items itself
    Component {
        id: snapListComp
        ListView {
            width: 384
            height: 384
            model: 60
            spacing: 8
            snapMode: ListView.SnapToItem
            property bool rotarySnapSpeed: true
            delegate: Item { width: 384; height: 72 }
        }
    }
    // the same without the opt-in: the user's crown, one item per detent
    Component {
        id: plainComp
        ListView {
            width: 384
            height: 384
            model: 60
            spacing: 8
            snapMode: ListView.SnapToItem
            delegate: Item { width: 384; height: 72 }
        }
    }

    function test_1_picker_creeps_then_snaps_back() {
        var p = make(pickerComp)
        wait(100)
        var v = p.view
        compare(p.selectedOption, 30)
        rec.start(v)
        crown(12)
        tryVerify(function() { return rec.backAt() > 0 }, 3000, "the column comes back to its option")
        verify(rec.peak > 8 && rec.peak < 16,
               "half a detent creeps the column about 13.3 px towards the next option (moved " + rec.peak + ")")
        compare(p.selectedOption, 30, "no step: the same option")
        fuzzyCompare(v.contentY, rec.rest, 0.5, "at rest where it was")
    }

    function test_2_snap_back_waits_100ms_and_takes_100ms() {
        var p = make(pickerComp)
        wait(100)
        var v = p.view
        rec.start(v)
        crown(12)
        tryVerify(function() { return rec.backAt() > 0 }, 3000, "the column comes back")
        var back = rec.returnStartsAt()
        verify(back >= 95, "the snap to the closest option starts 100 ms after the crown event, not before (" + back + " ms)")
        verify(rec.backAt() >= 150, "100 ms of wait and a 100 ms tween: back no sooner than 150 ms (" + rec.backAt() + " ms)")
        var between = 0
        for (var i = 0; i < rec.samples.length; i++) {
            var s = rec.samples[i]
            if (s.t > rec.peakAt && Math.abs(s.d) > 0.5 && Math.abs(s.d) < Math.abs(rec.peak) - 0.5)
                between++
        }
        verify(between >= 1, "the snap back passes through positions in between: a tween, not a jump")
    }

    function test_3_backwards_creeps_the_other_way() {
        var p = make(pickerComp)
        wait(100)
        var v = p.view
        rec.start(v)
        crown(-12)
        tryVerify(function() { return rec.backAt() > 0 }, 3000, "the column comes back")
        verify(rec.peak < -8 && rec.peak > -16, "half a detent back creeps about 13.3 px back (moved " + rec.peak + ")")
        compare(p.selectedOption, 30)
    }

    function test_4_creep_then_step() {
        var p = make(pickerComp)
        wait(100)
        crown(18)
        compare(p.selectedOption, 30, "three quarters of a detent: no step yet")
        crown(12)
        compare(p.selectedOption, 31, "the rest of the detent (and more) within the gesture: one option")
        var cur = p.view.currentItem
        tryVerify(function() {
            return Math.abs(p.view.contentY - (cur.y - p.view.preferredHighlightBegin)) < 0.5
        }, 2000, "and the column rests on it")
        wait(300)
        compare(p.selectedOption, 31, "still one option")
    }

    function test_5_whole_detent_steps_without_creep() {
        var p = make(pickerComp)
        wait(100)
        crown(24)
        wait(400)
        compare(p.selectedOption, 31, "a detent: one option, as before")
    }

    function test_6_snapping_list_creeps_and_returns() {
        var v = make(snapListComp)
        wait(100)
        rec.start(v)
        crown(12)
        tryVerify(function() { return rec.backAt() > 0 }, 3000, "the list comes back to its item")
        // the list's item: 72 + 8 = 80 px, as the picker's
        verify(rec.peak > 8 && rec.peak < 16, "a snapping list with the opt-in creeps too (moved " + rec.peak + ")")
        fuzzyCompare(v.contentY, rec.rest, 0.5)
        crown(24)
        tryCompare(v, "contentY", rec.rest + 80, 2000, "a detent: the next item (the k200 glide)")
    }

    function test_7_plain_list_does_not_creep() {
        var v = make(plainComp)
        wait(100)
        rec.start(v)
        crown(12)
        wait(400)
        compare(rec.samples.length, 0, "the user's crown on a list without the opt-in: nothing moves for half a detent")
    }
}
