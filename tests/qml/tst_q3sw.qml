// WO-61-Q3 N61-06: the small Wear switch with its Material 3 and Material 2
// colour sets. Stock: the Wear OS 6 emulator, Settings S20-b (Battery Saver
// off: track x 288-335, y 166-185 on #2F3036, thumb #8B8B8F x 288-315),
// S18-b (Always-on screen on: thumb #D4C7FF x 308-335), Clock S29-b / S29-d
// (on #454648: thumb #FDE293 / #999999, track #8A8164 / #8B8C8D, y 121-140).
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Rectangle {
        id: host
        anchors.fill: parent
        color: "#000000"
    }

    TestCase {
        id: tc
        name: "Q3switch"
        when: windowShown

        function near(a, b, tol, msg) {
            verify(Math.abs(a - b) <= tol, msg + ": " + a + " != " + b + " (tol " + tol + ")")
        }
        function sameColor(a, b, msg) {
            var A = Qt.color(a), B = Qt.color(b)
            verify(Math.abs(A.r - B.r) < 0.004 && Math.abs(A.g - B.g) < 0.004 && Math.abs(A.b - B.b) < 0.004
                   && Math.abs(A.a - B.a) < 0.004, msg + ": " + A + " != " + B + " (a " + A.a + " / " + B.a + ")")
        }
        // a pixel within tol (0..255) of hex
        function pixelNear(img, x, y, hex, tol, msg) {
            var p = img.pixel(x, y), c = Qt.color(hex)
            var d = Math.max(Math.abs(p.r - c.r), Math.abs(p.g - c.g), Math.abs(p.b - c.b)) * 255
            verify(d <= tol, msg + " at " + x + "," + y + ": " + p + " != " + hex + " (" + d.toFixed(1) + ")")
        }
        function cleanup() {
            Theme.materialVersion = 3
            for (var i = host.children.length - 1; i >= 0; i--)
                host.children[i].destroy()
            wait(0)
        }
        function make(src) {
            return Qt.createQmlObject('import QtQuick; import org.asteroid.controls; ' + src, host)
        }
        // R13: a spring's motion read in its own time (as tst_controls.qml). A WearSpring with nothing to move,
        // started in the same turn as the switch's spring and before it, is advanced first in every frame from
        // the same start: its value (1 - (1 + t) e^-t) gives the switch's spring time in a frame of it, however
        // late a loaded host draws the frames (a wait of the wall clock overran the motion there)
        WearSpring { id: motionClock; stiffness: 1; dampingRatio: 1; visibilityThreshold: 1e-9 }
        function motionMs() {
            var v = motionClock.value, lo = 0, hi = 60
            for (var i = 0; i < 80; i++) {
                var t = (lo + hi) / 2
                if (1 - (1 + t) * Math.exp(-t) < v) lo = t; else hi = t
            }
            return Math.round((lo + hi) / 2 * 1000)
        }
        // the switch's progress in every frame after start() until it is end, with the spring's ms; tried again
        // (5 times at most) when no frame came between the start and the rest
        function progressFrames(sw, start, end) {
            var frames = []
            for (var attempt = 0; attempt < 5 && frames.length < 2; attempt++) {
                sw.checked = end !== 1
                tryCompare(sw, "progress", 1 - end, 5000)
                frames = []
                var rec = function () { frames.push({ ms: motionMs(), v: sw.progress }) }
                sw.progressChanged.connect(rec)
                motionClock.snapTo(0)
                motionClock.animateTo(1, 0)
                start()
                tryCompare(sw, "progress", end, 5000, "at rest")
                sw.progressChanged.disconnect(rec)
            }
            verify(frames.length > 1, "a frame on the way (5 tries): " + JSON.stringify(frames))
            return frames
        }

        // R26-B: the thumb and track colours run on their own spring (slow effects, 1.0/260, stock's selection
        // colours), at rest after the thumb's fast one: waited for (without a colour spring the colours rest
        // with the thumb)
        function colorsAtRest(sw) {
            tryVerify(function () { return sw.colorSpring === undefined || !sw.colorSpring.running }, 5000,
                      "the switch colours at rest")
        }

        // a 344 x 104 chip at x 20 with the switch 28 px from its end, as stock
        function chipWithSwitch(fill, checked) {
            return make('Rectangle { x: 20; y: 124; width: 344; height: 104; radius: 52; color: "' + fill + '";'
                        + ' property alias sw: s; Switch { id: s; x: parent.width - 28 - width;'
                        + ' anchors.verticalCenter: parent.verticalCenter; checked: ' + checked
                        + '; containerColor: "' + fill + '" } }')
        }

        function test_1_geometry() {
            compare(Theme.size.switchTrackWidth, 48, "track 24 dp")
            compare(Theme.size.switchTrackHeight, 20, "track 10 dp")
            compare(Theme.size.switchTrackBorder, 0, "no border")
            compare(Theme.size.switchThumbOff, 28, "thumb 14 dp off")
            compare(Theme.size.switchThumbOn, 28, "thumb 14 dp on")
            var sw = make('Switch { }')
            compare(sw.width, 48, "implicit width 24 dp")
            compare(sw.height, 28, "implicit height 14 dp")
            wait(250)
            compare(sw.progress, 0, "off")
            compare(sw._thumb.x, 0, "off thumb box from x 0")
            compare(sw._thumb.width, 28, "off thumb 28 px")
            compare(sw._thumb.y, -4, "4 px over the track above")
            compare(sw._track.y, 4, "track centred in the 28 px slot")
            compare(sw.thumbCenter, 14, "off centre 7 dp")
            // R13: at 90 and at 290 ms of the spring itself (fixed waits of the wall clock overran it under load:
            // "done after 177 ms" failed); each frame on the fast effects spring (1.0/1400) at its own time
            var fr = progressFrames(sw, function () { sw.checked = true }, 1)
            var w = Math.sqrt(1400) / 1000
            for (var i = 0; i < fr.length; i++) {
                var f = fr[i], at = 1 - (1 + w * f.ms) * Math.exp(-w * f.ms)
                if (i < fr.length - 1) {
                    verify(f.ms > 0, "moved in a frame, not at the start: " + f.v)
                    near(f.v, at, 1e-6, "on the fast effects spring at " + f.ms + " ms")
                    verify(f.ms < 90 || (f.v > 0.3 && f.v < 1), "moving at 90 ms: " + f.v + " at " + f.ms + " ms")
                }
                verify(f.ms < 290 || f.v === 1, "done after 177 ms: " + f.v + " at " + f.ms + " ms")
            }
            compare(sw.progress, 1, "done after 177 ms")
            compare(sw._thumb.x, 20, "on thumb box x 20-47 (ink 21-46)")
            compare(sw.thumbCenter, 34, "on centre 17 dp")
            mouseClick(sw)
            compare(sw.checked, false, "a tap toggles")
        }

        function test_2_m3Colors() {
            var sw = make('Switch { }')
            wait(250)
            sameColor(sw.thumbColor, "#8B8B8F", "off thumb")
            sameColor(sw.trackColor, Qt.tint("#2F3036", Qt.rgba(0xE8 / 255, 0xE7 / 255, 0xEE / 255, 0.38)), "off track onSurface 38 % over surfaceContainer")
            sw.checked = true
            // R13: the colours of the switch at rest (a fixed 300 ms of the wall clock caught the spring short of
            // it under load: "on thumb tertiary")
            tryCompare(sw, "progress", 1, 5000, "on, at rest")
            colorsAtRest(sw)
            sameColor(sw.thumbColor, "#D4C7FF", "on thumb tertiary")
            sameColor(sw.trackColor, Qt.tint("#2F3036", Qt.rgba(0xD4 / 255, 0xC7 / 255, 1, 0.38)), "on track tertiary 38 %")
            sw.containerColor = "transparent"
            sameColor(sw.trackColor, Qt.rgba(0xD4 / 255, 0xC7 / 255, 1, 0.38), "translucent without a container")
            sw.enabled = false
            colorsAtRest(sw)
            sameColor(sw.thumbColor, Qt.rgba(0xE8 / 255, 0xE7 / 255, 0xEE / 255, 0.12), "disabled thumb onSurface 12 %")
            sameColor(sw.trackColor, Qt.rgba(0xE8 / 255, 0xE7 / 255, 0xEE / 255, 0.12), "disabled track onSurface 12 %")
        }

        function test_3_m2Colors() {
            Theme.materialVersion = 2
            var sw = make('Switch { containerColor: "#454648" }')
            wait(250)
            sameColor(sw.thumbColor, "#999999", "off thumb #999999")
            var t = sw.trackColor
            near(Math.round(t.r * 255), 0x8B, 1, "off track R"); near(Math.round(t.g * 255), 0x8C, 1, "off track G"); near(Math.round(t.b * 255), 0x8D, 1, "off track B")
            sw.checked = true
            tryCompare(sw, "progress", 1, 5000, "on, at rest")   // R13: at rest, not a fixed 300 ms
            colorsAtRest(sw)
            sameColor(sw.thumbColor, "#FDE293", "on thumb secondary")
            t = sw.trackColor
            near(Math.round(t.r * 255), 0x8A, 1, "on track R"); near(Math.round(t.g * 255), 0x81, 1, "on track G"); near(Math.round(t.b * 255), 0x64, 1, "on track B")
        }

        // rendered as stock: S20-b (M3 off on #2F3036) and S29-b / S29-d (M2 on #454648)
        function test_4_pixels() {
            var c = chipWithSwitch("#2F3036", false)
            wait(250)
            waitForRendering(c)
            var img = grabImage(top)
            img.save("shots/sw-m3-off.png")
            // the chip's switch box is x 288-335 (28 px in from 363), centred on y 176
            pixelNear(img, 301, 176, "#8B8B8F", 3, "off thumb centre")
            pixelNear(img, 289, 176, "#8B8B8F", 3, "off thumb from x 288")
            pixelNear(img, 324, 176, "#74757C", 3, "off track")
            pixelNear(img, 324, 167, "#74757C", 3, "track top row 166")
            pixelNear(img, 324, 164, "#2F3036", 3, "chip above the track")
            pixelNear(img, 301, 164, "#8B8B8F", 3, "thumb 4 px over the track")
            verify(img.pixel(301, 190).r * 255 < 0x2F - 4, "the shadow under the thumb: " + img.pixel(301, 190))
            c.sw.checked = true
            tryCompare(c.sw, "progress", 1, 5000, "on, at rest")   // R13: at rest, not a fixed 300 ms
            colorsAtRest(c.sw)
            waitForRendering(c)
            img = grabImage(top)
            img.save("shots/sw-m3-on.png")
            pixelNear(img, 321, 176, "#D4C7FF", 3, "on thumb")
            pixelNear(img, 334, 176, "#D4C7FF", 3, "on thumb to x 335")
            pixelNear(img, 298, 176, "#6E6982", 4, "on track over #2F3036")
            c.destroy()

            Theme.materialVersion = 2
            c = chipWithSwitch("#454648", true)
            wait(300)
            waitForRendering(c)
            img = grabImage(top)
            img.save("shots/sw-m2-on.png")
            pixelNear(img, 321, 176, "#FDE293", 3, "M2 on thumb")
            pixelNear(img, 298, 176, "#8A8164", 3, "M2 on track")
            c.sw.checked = false
            tryCompare(c.sw, "progress", 0, 5000, "off, at rest")   // R13: at rest, not a fixed 300 ms
            colorsAtRest(c.sw)
            waitForRendering(c)
            img = grabImage(top)
            img.save("shots/sw-m2-off.png")
            pixelNear(img, 301, 176, "#999999", 3, "M2 off thumb")
            pixelNear(img, 324, 176, "#8B8C8D", 3, "M2 off track")
        }
    }
}
