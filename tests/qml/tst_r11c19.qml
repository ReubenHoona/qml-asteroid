// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R11 C-19: Developer options > Debug layouts as stock draws it (ViewGroup.onDebugDraw; Compose's layout bounds):
// every visible item's bounds in red, one pixel inside them, and its corners in stock's blue over the red
// (rgb(63, 127, 255), 8 dp long, 1 dp wide). DebugLayout (C++) draws it for the Application (R7 drew the corners
// only, in a Canvas walked from JS) and for the launcher's own scene (its DebugLayoutOverlay). An item with
// `debugLayoutLeaf: true` is drawn but not what is inside it (a watch face: one surface in stock); the items that
// hold the overlay (its Loader) are not drawn.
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

    Component {
        id: sceneComp
        Item {
            id: sceneRoot
            width: 384; height: 384
            property alias overlay: loader.item
            Rectangle {
                objectName: "leaf"
                x: 20; y: 30; width: 100; height: 60; color: "#202020"
                property bool debugLayoutLeaf: true
                Rectangle { x: 10; y: 10; width: 20; height: 20; color: "#303030" }
            }
            Item {
                x: 200; y: 200; width: 100; height: 100
                Rectangle { x: 10; y: 20; width: 30; height: 40; color: "#303030" }
                Item { x: 50; y: 50; width: 10; height: 10; visible: false }
            }
            Loader {
                id: loader
                anchors.fill: parent
                sourceComponent: DebugLayout { target: sceneRoot }
            }
        }
    }

    TestCase {
        name: "R11C19"
        when: windowShown

        function isRed(p) { return p.r > 0.9 && p.g < 0.1 && p.b < 0.1 }
        function isBlue(p) { return Math.abs(p.r - 63 / 255) < 0.05 && Math.abs(p.g - 127 / 255) < 0.05 && p.b > 0.95 }

        function test_1_bounds_in_red() {
            var app = createTemporaryObject(appComp, top)
            app._debugLayout = true
            tryVerify(function () { return app._debugLayoutItem !== null }, 3000)
            var c = app._debugLayoutItem
            tryVerify(function () { return c.count > 0 }, 3000)
            wait(100)
            var img = grabImage(top)
            // the box [100, 120, 120, 80]: its edges, one pixel inside the bounds
            verify(isRed(img.pixel(160, 120)), "top edge: " + img.pixel(160, 120))
            verify(isRed(img.pixel(160, 199)), "bottom edge: " + img.pixel(160, 199))
            verify(isRed(img.pixel(100, 160)), "left edge: " + img.pixel(100, 160))
            verify(isRed(img.pixel(219, 160)), "right edge: " + img.pixel(219, 160))
            verify(!isRed(img.pixel(160, 121)), "one pixel wide: " + img.pixel(160, 121))
            verify(!isRed(img.pixel(160, 200)), "inside the bounds: " + img.pixel(160, 200))
            verify(!isRed(img.pixel(160, 160)), "nothing inside")
            // the corners over the red
            verify(isBlue(img.pixel(101, 121)), "top left corner: " + img.pixel(101, 121))
            verify(isBlue(img.pixel(218, 198)), "bottom right corner: " + img.pixel(218, 198))
            verify(isBlue(img.pixel(100 + Theme.dp(8) - 2, 120)), "8 dp along the top")
            verify(isRed(img.pixel(100 + Theme.dp(8) + 2, 120)), "then the red edge")
            img.save((typeof SHOTS !== "undefined" ? SHOTS : "/tmp") + "/r11c19-debug-layout.png")
            app._debugLayout = false
            tryCompare(app, "_debugLayoutItem", null, 3000)
        }

        function test_2_leaf_and_host() {
            var s = createTemporaryObject(sceneComp, top)
            var c = s.overlay
            verify(c !== null)
            tryVerify(function () { return c.count > 0 }, 3000)
            var got = JSON.stringify(c.rects)
            var has = function (r) { return got.indexOf(JSON.stringify(r)) >= 0 }
            verify(has([20, 30, 100, 60]), "the leaf: " + got)
            verify(!has([30, 40, 20, 20]), "not what is inside a leaf: " + got)
            verify(has([200, 200, 100, 100]) && has([210, 220, 30, 40]), "an item and its child: " + got)
            verify(!has([250, 250, 10, 10]), "not an invisible item")
            verify(!has([0, 0, 384, 384]), "not the scene, nor the overlay's Loader: " + got)
            compare(c.count, 3)
            compare(c.refresh(), false, "a still scene: not drawn again")
        }
    }
}
