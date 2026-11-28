// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R7 C-19: the Developer options readers of the controls that R6 left (Settings' rows behind their -supported gates):
// - Window animation scale and Transition animation scale (/org/asteroidos/developer/window-animation-scale,
//   transition-animation-scale; stock window_animation_scale, transition_animation_scale, 1x by default):
//   Motion.windowScale / windowDuration() (a window's own animation: the keyboard, stock's input method window) and
//   Motion.transitionScale / transitionDuration() (the launcher's task transitions); Reduce animations sets both to 0;
// - Debug layouts (/org/asteroidos/developer/debug-layout; stock debug.layout, ViewGroup.onDebugDraw): the corners of
//   every visible item of the application, rgb(63, 127, 255), 8 dp long and 1 dp wide.
// The image's database has none of the keys and a test writes no dconf: the defaults hold; Debug layouts is turned on
// through the Application's _debugLayout (what the key sets).
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Rectangle { anchors.fill: parent; color: "#000000" }

    Component {
        id: appComp
        Application {
            width: 384; height: 384
            property alias box: box
            Rectangle { id: box; x: 100; y: 120; width: 120; height: 80; color: "#404040" }
        }
    }

    TestCase {
        name: "R7C19"
        when: windowShown

        function test_1_scale_readers() {
            compare(Motion._windowScale.key, "/org/asteroidos/developer/window-animation-scale")
            compare(Motion._transitionScale.key, "/org/asteroidos/developer/transition-animation-scale")
            compare(Motion.windowScale, 1, "unset: 1x")
            compare(Motion.transitionScale, 1, "unset: 1x")
            compare(Motion.windowDuration(150), 150)
            compare(Motion.transitionDuration(250), 250)
            // the same rule as the animator scale: Animation off .. 10x, Reduce animations 0
            compare(Motion.scaleFor(false, 0), 0)
            compare(Motion.scaleFor(false, "5"), 5)
            compare(Motion.scaleFor(true, 2), 0)
        }

        function test_2_keyboard_takes_the_window_scale() {
            // at 1x the input method window still slides and fades in 200 / 150 ms (the windowDuration of 1x); it opens
            // as it is made
            var kb = createTemporaryQmlObject('import QtQuick; import org.asteroid.controls; WearKeyboard { width: 384; height: 384 }', top)
            verify(kb !== null)
            wait(60)
            verify(kb.opacity < 1, "fading in: " + kb.opacity)
            tryCompare(kb, "opacity", 1, 2000)
            var closed = false, between = 0
            kb.closed.connect(function () { closed = true })
            kb.opacityChanged.connect(function () { if (kb.opacity > 0 && kb.opacity < 1) between++ })
            var t0 = Date.now()
            kb.hide()
            tryVerify(function () { return closed }, 2000)
            verify(between > 0, "faded out through values between 1 and 0")
            verify(Date.now() - t0 >= 120, "the 150 ms window animation: " + (Date.now() - t0))
        }

        function test_3_debug_layouts() {
            var app = createTemporaryObject(appComp, top)
            verify(app !== null)
            compare(app._debugLayoutItem, null, "nothing made while the switch is off")
            app._debugLayout = true
            tryVerify(function () { return app._debugLayoutItem !== null }, 3000)
            var c = app._debugLayoutItem
            tryVerify(function () { return c.rects.length > 0 }, 3000)
            var has = function (r) { return JSON.stringify(c.rects).indexOf(JSON.stringify(r)) >= 0 }
            verify(has([100, 120, 120, 80]), "the item's bounds: " + JSON.stringify(c.rects).slice(0, 200))
            compare(c.lineLength, Theme.dp(8))
            wait(100)
            var img = grabImage(top)
            var corner = img.pixel(101, 121)
            verify(Math.abs(corner.r - 63 / 255) < 0.05 && Math.abs(corner.g - 127 / 255) < 0.05 && Math.abs(corner.b - 1) < 0.05,
                   "a corner in stock's blue: " + corner)
            var along = img.pixel(100 + Theme.dp(8) - 2, 120)
            verify(along.b > 0.9 && along.r < 0.4, "the stroke runs 8 dp along the top: " + along)
            var mid = img.pixel(160, 160)
            verify(!(mid.b > 0.9 && mid.r < 0.4), "nothing inside the item")
            grabImage(top).save((typeof SHOTS !== "undefined" ? SHOTS : "/tmp") + "/r7c19-debug-layout.png")
            // a moved item: drawn again where it is now (after the next frame)
            app.box.x = 200
            tryVerify(function () { return has([200, 120, 120, 80]) }, 3000)
            verify(!has([100, 120, 120, 80]))
            // a still screen: no new drawing (the corners are the same)
            wait(100)
            verify(c.refresh() === false, "nothing moved: not drawn again")
            app._debugLayout = false
            tryCompare(app, "_debugLayoutItem", null, 3000)
        }
    }
}
