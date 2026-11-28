// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R8 C-08: the screen reader's agent (ScreenReaderAgent, src/controls/src/screenreaderagent.*) and the
// Application's part of it (the agent while /org/asteroidos/a11y/screen-reader is on, the focus outline):
// which items are nodes (TalkBack's rules: controls, clickable items with the texts they hold, named items,
// texts on their own), what shows (visible, opaque, on screen, inside clipping parents), the reading order,
// next/previous with the edge, explore by touch, activation (the item's own press action, or a tap at its
// middle), the long press, the scroll into view and on at the end of a list, the launcher's window layer and
// opaque panels, and the JSON of the bus. The agent is kept off the session bus (_screenReaderLocal).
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
            id: app
            _screenReaderLocal: true
            _screenReader: true
            showTime: false
            property int rowClicks: 0
            property int okPresses: 0
            property int okClicks: 0
            property int holds: 0
            property alias sw: sw
            property alias okButton: okButton
            property alias row: row
            Text {
                y: 20; x: 60; width: 264; height: 40
                text: "Display"
                color: "white"
                Accessible.role: Accessible.Heading
                Accessible.name: text
            }
            Item {
                id: row
                x: 60; y: 70; width: 264; height: 60
                Text { anchors.centerIn: parent; text: "Connectivity"; color: "white" }
                Text { anchors.bottom: parent.bottom; text: "Wi-Fi, Bluetooth"; color: "grey" }
                MouseArea {
                    anchors.fill: parent
                    onClicked: app.rowClicks++
                    onPressAndHold: app.holds++
                }
            }
            Rectangle {
                id: okButton
                x: 60; y: 140; width: 120; height: 50
                color: "#303030"
                Text { anchors.centerIn: parent; text: "label inside"; color: "white" }
                Accessible.role: Accessible.Button
                Accessible.name: "OK"
                Accessible.onPressAction: app.okPresses++
                MouseArea { anchors.fill: parent; onClicked: app.okClicks++ }
            }
            Switch {
                id: sw
                x: 200; y: 140
                checked: true
                Accessible.name: "Wi-Fi"
            }
            Text { x: 60; y: 200; text: "Plain text"; color: "white" }
            Text { x: 60; y: 230; text: "Not shown"; visible: false }
            Text { x: 60; y: 250; text: "Transparent"; opacity: 0 }
            Text { x: 500; y: 250; text: "Off the screen" }
            Item {
                x: 60; y: 270; width: 100; height: 20; clip: true
                Text { y: 40; text: "Clipped away" }
            }
            Item {
                x: 60; y: 290; width: 200; height: 40
                Accessible.name: "10:09"
                Accessible.role: Accessible.Clock
                Text { text: "10"; color: "white" }
                Text { x: 40; text: "09"; color: "white" }
            }
            Text { x: 60; y: 335; text: "Ignored"; Accessible.ignored: true }
        }
    }

    Component {
        id: listComp
        Item {
            width: 384; height: 384
            property alias view: view
            property alias agent: agent
            property int lastClicked: -1
            property int clicks: 0
            ListView {
                id: view
                anchors.fill: parent
                model: 30
                clip: true
                delegate: Item {
                    width: view.width; height: 80
                    Text { anchors.centerIn: parent; text: "Item " + index; color: "white" }
                    MouseArea { anchors.fill: parent; onClicked: { lastClicked = index; clicks++ } }
                }
            }
            ScreenReaderAgent { id: agent; root: view.parent }
        }
    }

    Component {
        id: layerComp
        Item {
            width: 384; height: 384
            property alias agent: agent
            property alias over: over
            property alias opaque: opaque
            Text { x: 10; y: 10; text: "Under"; color: "white" }
            Item { id: windows; anchors.fill: parent; Text { x: 10; y: 40; text: "In the application" } }
            Text { id: over; x: 10; y: 80; text: "Over"; color: "white" }
            Rectangle {
                id: opaque
                anchors.fill: parent
                visible: false
                property bool eosA11yOpaque: true
                color: "black"
                Text { x: 10; y: 120; text: "Panel"; color: "white" }
            }
            ScreenReaderAgent { id: agent; root: windows.parent; windowLayer: windows }
        }
    }

    Component {
        id: slotComp
        Item {
            id: slotRoot
            width: 384; height: 384
            property alias agent: agent
            property int taps: 0
            // a slot (a Loader in quick settings) holding a control that is a MouseArea of its own
            Item {
                x: 60; y: 60; width: 120; height: 120
                MouseArea {
                    anchors.fill: parent
                    onClicked: taps++
                    Accessible.role: Accessible.Button
                    Accessible.name: "Flashlight"
                }
            }
            ScreenReaderAgent { id: agent; root: slotRoot }
        }
    }

    // R9: a watch face with complications on it (the face one node as tall as the screen, each slot its own)
    Component {
        id: faceComp
        Item {
            id: faceRoot
            width: 384; height: 384
            property alias agent: agent
            Item {
                anchors.fill: parent
                Accessible.role: Accessible.Pane
                Accessible.name: "10:09, Sunday 29 November"
                Text { anchors.centerIn: parent; text: "10:09"; color: "white" }
                Repeater {
                    model: [{ n: "Date", x: 152, y: 40 }, { n: "Steps", x: 40, y: 152 }, { n: "Battery", x: 264, y: 152 },
                            { n: "Heart rate", x: 152, y: 264 }]
                    delegate: Item {
                        x: modelData.x; y: modelData.y; width: 80; height: 80
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.n
                        Accessible.onPressAction: {}
                        MouseArea { anchors.fill: parent }
                    }
                }
            }
            ScreenReaderAgent { id: agent; root: faceRoot }
        }
    }

    // R9: an InlineSlider (adjustable) and a long-pressable button
    Component {
        id: sliderComp
        Item {
            id: sliderRoot
            width: 384; height: 384
            property alias agent: agent
            property alias slider: slider
            property int level: 5
            InlineSlider {
                id: slider
                x: 20; y: 160; width: 344
                from: 0; to: 10; stepSize: 1
                value: sliderRoot.level
                valueDescription: sliderRoot.level + " of 10"
                onMoved: (v) => sliderRoot.level = v
            }
            ScreenReaderAgent { id: agent; root: sliderRoot }
        }
    }

    // R9: a keyboard as WearKeyboard draws it: key items with labels, one MouseArea over all of them
    Component {
        id: keyComp
        Item {
            id: keyRoot
            width: 384; height: 384
            property alias agent: agent
            property string typed: ""
            Repeater {
                model: ["q", "w"]
                delegate: Item {
                    property bool eosA11yKey: true
                    x: 10 + index * 50; y: 10; width: 40; height: 40
                    Text { anchors.centerIn: parent; text: modelData; color: "white" }
                }
            }
            Text { x: 10; y: 300; text: "Not a key"; color: "white" }
            MouseArea {
                anchors.fill: parent
                onClicked: (mouse) => { if (mouse.y < 60) keyRoot.typed += mouse.x < 55 ? "q" : "w" }
            }
            ScreenReaderAgent { id: agent; root: keyRoot }
        }
    }

    function names(list) {
        var out = []
        for (var i = 0; i < list.length; i++)
            out.push(list[i].name)
        return out
    }

    TestCase {
        name: "ScreenReader"
        when: windowShown

        function test_1_off_nothing() {
            var app = createTemporaryObject(appComp, top, { _screenReader: false })
            verify(app)
            compare(app._screenReaderAgent, null, "no agent while the reader is off")
            app._screenReader = true
            tryVerify(function () { return app._screenReaderAgent !== null })
            compare(app._screenReaderAgent.service, false)
        }

        function test_2_nodes() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            var ns = a.nodes()
            compare(JSON.stringify(names(ns)), JSON.stringify(["Display", "Connectivity, Wi-Fi, Bluetooth", "OK", "Wi-Fi", "Plain text", "10:09"]))
            compare(ns[0].role, "heading")
            compare(ns[1].role, "", "a clickable item has no role of its own")
            compare(ns[2].role, "button")
            compare(ns[3].role, "switch")
            compare(ns[3].checkable, true)
            compare(ns[3].checked, true)
            compare(ns[4].role, "")
            compare(ns[1].x, 60)
            compare(ns[1].y, 70)
            compare(ns[1].width, 264)
            compare(ns[1].height, 60)
            compare(ns[0].count, 6)
            app.sw.checked = false
            compare(a.nodes()[3].checked, false)
        }

        function test_2b_time_text_is_one_node() {
            var app = createTemporaryObject(appComp, top, { showTime: true })
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var ns = app._screenReaderAgent.nodes()
            // the curved time: one node with its text, not a node per character
            compare(ns[0].name, TimeFormat.clock(new Date()).replace(/\s+/g, " ").trim())
            compare(ns.length, 7)
        }

        function test_3_next_previous_edge() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            compare(a.hasFocus, false)
            var n = a.next()
            compare(n.name, "Display", "nothing focused: the first node")
            compare(n.edge, false)
            compare(a.next().name, "Connectivity, Wi-Fi, Bluetooth")
            compare(a.next().name, "OK")
            compare(a.previous().name, "Connectivity, Wi-Fi, Bluetooth")
            a.last()
            n = a.next()
            compare(n.name, "10:09", "the last node stays")
            compare(n.edge, true, "no wrap")
            a.first()
            n = a.previous()
            compare(n.name, "Display")
            compare(n.edge, true)
            a.clear()
            compare(a.hasFocus, false)
            compare(a.previous().name, "10:09", "nothing focused: back from the end")
        }

        function test_4_focus_outline() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            var ring = findChild(app, "screenReaderFocus")
            verify(ring)
            compare(ring.visible, false)
            a.focusOn(app.okButton)
            tryCompare(ring, "visible", true)
            compare(ring.x, 60)
            compare(ring.y, 140)
            compare(ring.width, 120)
            compare(ring.height, 50)
            compare(ring.border.color.toString(), "#bf39b500")
            // the node moves: the outline follows it after the next frame
            app.okButton.x = 80
            tryCompare(ring, "x", 80)
            // hidden: no outline; shown again: back
            app.okButton.visible = false
            tryCompare(ring, "visible", false)
            app.okButton.visible = true
            tryCompare(ring, "visible", true)
            a.clear()
            compare(ring.visible, false)
        }

        function test_5_explore() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            compare(a.at(100, 100).name, "Connectivity, Wi-Fi, Bluetooth")
            compare(a.focusItem, app.row)
            compare(a.at(70, 210).name, "Plain text")
            var none = a.at(370, 370)
            compare(none.name, undefined, "nothing there: nothing")
            compare(a.current().name, "Plain text", "the focus stays")
        }

        function test_6_activate() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            compare(a.activate(), false, "nothing focused")
            a.focusOn(app.row)
            verify(a.activate())
            compare(app.rowClicks, 1, "a tap at its middle")
            a.focusOn(app.okButton)
            verify(a.activate())
            compare(app.okPresses, 1, "its own press action")
            compare(app.okClicks, 0, "and no tap")
            a.focusOn(app.sw)
            var was = app.sw.checked
            verify(a.activate())
            tryCompare(app.sw, "checked", !was)
            app.row.enabled = false
            a.focusOn(app.row)
            compare(a.current().enabled, false)
            compare(a.activate(), false, "disabled: nothing")
        }

        function test_7_long_press() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            a.focusOn(app.row)
            var spy = createTemporaryObject(spyComp, top, { target: a, signalName: "tapped" })
            verify(a.longPress())
            compare(spy.count, 1)
            compare(spy.signalArguments[0][2], true)
            tryCompare(app, "holds", 1, 3000)
            wait(50)
            compare(app.rowClicks, 0, "a long press is not a click")
        }

        function test_8_list_scrolls() {
            var s = createTemporaryObject(listComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.next()
            compare(n.name, "Item 0")
            compare(n.scrollable, true)
            var seen = [n.name]
            for (var i = 0; i < 9; i++)
                seen.push(a.next().name)
            compare(JSON.stringify(seen), JSON.stringify(["Item 0", "Item 1", "Item 2", "Item 3", "Item 4", "Item 5",
                                                          "Item 6", "Item 7", "Item 8", "Item 9"]))
            verify(s.view.contentY > 300, "the list went on: " + s.view.contentY)
            // the focused item is fully in the view
            var r = a.current()
            verify(r.y >= 0 && r.y + r.height <= 384 + 0.5, JSON.stringify(r))
            compare(r.height, 80)
            verify(a.activate())
            compare(s.clicks, 1)
            compare(s.lastClicked, 9)
            for (i = 0; i < 9; i++)
                a.previous()
            compare(a.current().name, "Item 0")
            compare(s.view.contentY, 0)
            // the end of the list: the last one stays
            for (i = 0; i < 40; i++)
                n = a.next()
            compare(n.name, "Item 29")
            compare(n.edge, true)
            // scroll by a page, both ways
            s.view.contentY = 0
            verify(a.scroll(1))
            verify(s.view.contentY > 200)
            verify(a.scroll(-1))
            compare(s.view.contentY, 0)
            compare(a.scroll(-1), false, "at the start")
        }

        function test_9_window_layer_and_opaque() {
            var s = createTemporaryObject(layerComp, top)
            waitForRendering(s)
            var a = s.agent
            compare(JSON.stringify(names(a.nodes())), JSON.stringify(["Over"]), "under the window layer: not read; in it: the application's")
            compare(a.windowShown, false, "something of the launcher is over it")
            s.over.visible = false
            compare(a.nodes().length, 0)
            compare(a.windowShown, true, "only the application: its agent answers")
            s.opaque.visible = true
            compare(JSON.stringify(names(a.nodes())), JSON.stringify(["Panel"]))
            compare(a.windowShown, false, "an opaque panel over the application")
            // beside the screen (a page of a pager) or small: it hides nothing
            s.opaque.anchors.fill = undefined
            s.opaque.width = 384
            s.opaque.height = 384
            s.opaque.x = 384
            compare(a.nodes().length, 0, "only the application again")
            compare(a.windowShown, true)
            s.opaque.x = 0
            s.opaque.width = 200
            s.opaque.height = 200
            compare(JSON.stringify(names(a.nodes())), JSON.stringify(["Panel"]), "a small panel: its own text only")
        }

        function test_11_control_inside_a_slot() {
            var s = createTemporaryObject(slotComp, top)
            waitForRendering(s)
            var ns = s.agent.nodes()
            compare(ns.length, 1)
            compare(ns[0].name, "Flashlight", "the control, not its slot")
            compare(ns[0].role, "button")
            s.agent.next()
            verify(s.agent.activate())
            compare(s.taps, 1)
        }

        // R9: what the usage hints need (TalkBack ClickableHint, LongClickableHint)
        function test_12_hint_fields() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var ns = app._screenReaderAgent.nodes()
            compare(ns[0].name, "Display")
            compare(ns[0].clickable, false, "a heading: no double tap")
            compare(ns[1].clickable, true, "the row a tap reaches")
            compare(ns[1].longClickable, true, "its MouseArea has onPressAndHold")
            compare(ns[2].clickable, true)
            compare(ns[2].longClickable, false, "OK: no long press")
            compare(ns[3].clickable, true, "the switch")
            compare(ns[4].clickable, false, "a text")
            compare(ns[2].adjustable, false)
            compare(ns[1].listIndex, -1, "not in a list")
            compare(ns[1].listCount, -1)
            compare(ns[1].list, "")
            compare(ns[1].scrollPercent, -1, "not in a view")
        }

        // R9: the position in a list (CollectionItemInfo) and the scroll that brought a node in
        function test_13_list_position() {
            var s = createTemporaryObject(listComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.next()
            compare(n.name, "Item 0")
            compare(n.listIndex, 0)
            compare(n.listCount, 30)
            verify(n.list !== "", "the list's id")
            compare(n.scrolled, false)
            compare(n.scrollPercent, 0, "at the start")
            var list = n.list
            n = a.next()
            compare(n.listIndex, 1)
            compare(n.list, list, "the same list")
            // on to the one the screen cuts: scrolled in
            for (var i = 0; i < 3; i++)
                n = a.next()
            compare(n.name, "Item 4")
            compare(n.listIndex, 4)
            compare(n.scrolled, true, "the list scrolled to show it")
            verify(n.scrollPercent > 0 && n.scrollPercent < 100, "between the ends: " + n.scrollPercent)
            n = a.current()
            compare(n.scrolled, false, "nothing scrolled now")
            for (i = 0; i < 40; i++)
                n = a.next()
            compare(n.listIndex, 29)
            compare(n.scrollPercent, 100)
        }

        // R9: a slider steps with its own increase / decrease actions; a button has none
        function test_14_adjust() {
            var s = createTemporaryObject(sliderComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.focusOn(s.slider)
            compare(n.role, "slider")
            compare(n.adjustable, true)
            compare(n.description, "5 of 10")
            n = a.adjust(1)
            compare(s.level, 6)
            compare(n.description, "6 of 10", "the node as it reads now")
            a.adjust(-1)
            a.adjust(-1)
            compare(s.level, 4)
            s.slider.active = false
            a.adjust(1)
            compare(s.level, 4, "inactive: nothing")
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            app._screenReaderAgent.focusOn(app.okButton)
            compare(JSON.stringify(app._screenReaderAgent.adjust(1)), "{}", "no increase action: nothing")
            compare(app.okPresses, 0)
        }

        // R9: the headings and controls reading controls
        function test_15_next_role() {
            var app = createTemporaryObject(appComp, top)
            tryVerify(function () { return app._screenReaderAgent !== null })
            waitForRendering(app)
            var a = app._screenReaderAgent
            var n = a.nextRole("heading", 1)
            compare(n.name, "Display")
            n = a.nextRole("heading", 1)
            compare(n.edge, true, "no next heading")
            compare(a.current().name, "Display", "the focus stays where it was")
            n = a.nextRole("control", 1)
            compare(n.name, "Connectivity, Wi-Fi, Bluetooth", "the next node a double tap uses")
            n = a.nextRole("control", 1)
            compare(n.name, "OK")
            n = a.nextRole("heading", -1)
            compare(n.name, "Display")
        }

        // R9: a node as tall as the screen (the face) is a row of its own; its slots keep their rows
        function test_16_face_and_complications() {
            var s = createTemporaryObject(faceComp, top)
            waitForRendering(s)
            compare(JSON.stringify(names(s.agent.nodes())),
                    JSON.stringify(["10:09, Sunday 29 November", "Date", "Steps", "Battery", "Heart rate"]))
            var a = s.agent
            compare(a.next().name, "10:09, Sunday 29 November")
            var n = a.next()
            compare(n.name, "Date")
            compare(n.role, "button")
            compare(n.clickable, true)
        }

        // R9: a keyboard's key (WearKeyboard's delegate: eosA11yKey) says so, for lift to type
        function test_17_key() {
            var s = createTemporaryObject(keyComp, top)
            waitForRendering(s)
            var ns = s.agent.nodes()
            compare(JSON.stringify(names(ns)), JSON.stringify(["q", "w", "Not a key"]))
            compare(ns[0].key, true)
            compare(ns[1].key, true)
            compare(ns[2].key, false)
            s.agent.at(30, 30)
            verify(s.agent.activate())
            compare(s.typed, "q", "a tap at the key's middle types it")
        }

        function test_10_json() {
            var s = createTemporaryObject(layerComp, top)
            var j = s.agent.toJson({ name: "Wi-Fi", role: "switch", checked: true, x: 1.5 })
            var o = JSON.parse(j)
            compare(o.name, "Wi-Fi")
            compare(o.role, "switch")
            compare(o.checked, true)
            compare(o.x, 1.5)
            compare(s.agent.toJson({}), "{}")
        }
    }

    Component {
        id: spyComp
        SignalSpy {}
    }
}
