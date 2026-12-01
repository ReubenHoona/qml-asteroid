// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R16 C-controls: RemorseTimer, the cancellable countdown before a critical action (Settings' Updates page uses it
// before an install; no test before): hidden and not taking taps until start(); triggered exactly once after the
// duration and then hidden; a tap while it counts cancels it (cancelled once, never triggered), also a tap during
// the fade-in and a second tap during the fade-out; start() again after a cancel triggers once; the seconds count
// down from floor(duration / 1000).
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Component {
        id: rComp
        Item {
            id: host
            anchors.fill: parent
            property alias remorse: r
            property int hostTaps: 0
            MouseArea { anchors.fill: parent; onClicked: host.hostTaps++ }
            RemorseTimer { id: r; duration: 1500; action: "Installing"; cancelText: "Tap to cancel" }
        }
    }
    SignalSpy { id: trig; signalName: "triggered" }
    SignalSpy { id: canc; signalName: "cancelled" }

    TestCase {
        id: tc
        name: "R16Remorse"
        when: windowShown

        function make(duration) {
            var h = createTemporaryObject(rComp, top)
            verify(h, "created")
            if (duration)
                h.remorse.duration = duration
            trig.clear(); canc.clear()
            trig.target = h.remorse
            canc.target = h.remorse
            waitForRendering(h)
            return h
        }

        function test_01_hidden_until_started() {
            var h = make()
            compare(h.remorse.opacity, 0)
            compare(h.remorse.visible, false)
            mouseClick(h, 192, 192)
            compare(h.hostTaps, 1, "the screen below takes the tap")
            wait(400)
            compare(canc.count, 0, "nothing to cancel")
            compare(trig.count, 0)
        }

        function test_02_triggers_once() {
            var h = make(1500)
            h.remorse.start()
            tryCompare(h.remorse, "opacity", 1, 2000)
            verify(h.remorse.visible)
            compare(h.remorse.countdownSeconds, 1)
            tryCompare(trig, "count", 1, 4000, "triggered after the duration")
            wait(600)
            compare(trig.count, 1, "exactly once")
            compare(canc.count, 0, "not cancelled")
            tryCompare(h.remorse, "visible", false, 1000, "hidden once triggered")
            compare(h.hostTaps, 0)
            mouseClick(h, 192, 192)
            compare(h.hostTaps, 1, "the screen below takes taps again")
        }

        function test_03_tap_cancels() {
            var h = make(1500)
            h.remorse.start()
            tryCompare(h.remorse, "opacity", 1, 2000)
            mouseClick(h, 192, 192)
            tryCompare(canc, "count", 1, 2000, "cancelled")
            tryCompare(h.remorse, "visible", false, 1000)
            wait(1800)
            compare(trig.count, 0, "a cancelled action never runs")
            compare(canc.count, 1)
            compare(h.hostTaps, 0)
        }

        function test_04_tap_during_fade_in_and_double_tap() {
            var h = make(1500)
            h.remorse.start()
            wait(60)
            verify(h.remorse.visible, "already shown while fading in")
            mouseClick(h, 192, 192)
            wait(80)
            if (h.remorse.visible)
                mouseClick(h, 192, 192)     // a second tap while it fades out
            tryCompare(canc, "count", 1, 2000)
            wait(1800)
            compare(trig.count, 0, "cancelled during the fade-in: never runs")
            compare(canc.count, 1, "one cancel for two taps")
        }

        function test_05_start_again_after_a_cancel() {
            var h = make(1200)
            h.remorse.start()
            tryCompare(h.remorse, "opacity", 1, 2000)
            mouseClick(h, 192, 192)
            tryCompare(canc, "count", 1, 2000)
            tryCompare(h.remorse, "visible", false, 1000)
            h.remorse.start()
            tryCompare(h.remorse, "opacity", 1, 2000)
            compare(h.remorse.countdownSeconds, 1, "the count starts over")
            compare(h.remorse.arcValue > 50, true, "the arc starts over: " + h.remorse.arcValue)
            tryCompare(trig, "count", 1, 4000)
            wait(500)
            compare(trig.count, 1, "the second run triggers once")
            compare(canc.count, 1, "the first cancel is not repeated")
        }

        function test_06_seconds_count_down() {
            var h = make(3000)
            var seen = []
            h.remorse.countdownSecondsChanged.connect(function () { seen.push(h.remorse.countdownSeconds) })
            h.remorse.start()
            compare(h.remorse.countdownSeconds, 3)
            tryCompare(trig, "count", 1, 6000)
            wait(300)
            verify(seen.indexOf(2) >= 0 && seen.indexOf(1) >= 0, "3, 2, 1: " + JSON.stringify(seen))
            verify(h.remorse.countdownSeconds >= 0, "never below zero: " + h.remorse.countdownSeconds)
        }
    }
}
