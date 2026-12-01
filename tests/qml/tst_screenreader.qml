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
// R12: the picker's click labels and input focus, the slider's segment names, custom actions (SwipeToReveal)
// and click labels, the edit box's editing actions, a grid's rows and columns, a pager's pages.
// R15: the focused switch's checked state changing is a focusTextChanged too; the Stepper's buttons carry its value.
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

    // R12: a picker group (two columns, the first one being set)
    Component {
        id: pickerComp
        Item {
            id: pickerRoot
            width: 384; height: 384
            property alias agent: agent
            property alias group: group
            PickerGroup {
                id: group
                anchors.fill: parent
                columns: [group.twoDigitColumn("Hour", 24, function () { return 7 }),
                          group.twoDigitColumn("Minute", 60, function () { return 30 })]
            }
            ScreenReaderAgent { id: agent; root: pickerRoot }
        }
    }

    // R12: an InlineSlider whose application named nothing
    Component {
        id: plainSliderComp
        Item {
            id: psRoot
            width: 384; height: 384
            property alias agent: agent
            InlineSlider { x: 20; y: 140; width: 344; from: 0; to: 10; stepSize: 1; value: 5 }
            ScreenReaderAgent { id: agent; root: psRoot }
        }
    }

    // R12: a Stepper (its + and - buttons)
    // R15: a switch beside another one
    Component {
        id: switchComp
        Item {
            id: swRoot
            width: 384; height: 384
            property alias agent: agent
            property alias sw: sw
            property alias other: other
            Switch { id: sw; x: 40; y: 60; checked: true; Accessible.name: "Wi-Fi" }
            Switch { id: other; x: 40; y: 200; checked: false; Accessible.name: "Bluetooth" }
            ScreenReaderAgent { id: agent; root: swRoot }
        }
    }

    Component {
        id: stepperComp
        Item {
            id: stRoot
            width: 384; height: 384
            property alias agent: agent
            property alias stepper: stepper
            Stepper { id: stepper; anchors.fill: parent; from: 0; to: 10; value: 5 }
            ScreenReaderAgent { id: agent; root: stRoot }
        }
    }

    // R12: a card in a SwipeToReveal (its Clear as a custom action), an item with click labels
    Component {
        id: actionsComp
        Item {
            id: acRoot
            width: 384; height: 384
            property alias agent: agent
            property alias labelled: labelled
            property int cleared: 0
            property int opened: 0
            SwipeToReveal {
                x: 20; y: 100; width: 344; height: 100
                hasSecondaryAction: false
                onPrimaryAction: acRoot.cleared++
                Rectangle {
                    width: 344; height: 100
                    color: "#303030"
                    Text { anchors.centerIn: parent; text: "Ann: See you at 6"; color: "white" }
                    MouseArea { anchors.fill: parent; onClicked: acRoot.opened++ }
                }
            }
            Rectangle {
                id: labelled
                x: 20; y: 240; width: 200; height: 60
                color: "#303030"
                property string eosA11yClickLabel: "Open the message"
                property string eosA11yLongClickLabel: "Edit"
                Text { text: "Labelled"; color: "white" }
                MouseArea { anchors.fill: parent; onPressAndHold: {} }
            }
            ScreenReaderAgent { id: agent; root: acRoot }
        }
    }

    // R12: an edit box
    Component {
        id: editComp
        Item {
            id: edRoot
            width: 384; height: 384
            property alias agent: agent
            property alias input: input
            TextInput { id: input; x: 40; y: 150; width: 300; height: 40; text: "Hello there"; color: "white" }
            ScreenReaderAgent { id: agent; root: edRoot }
        }
    }

    // R12: a grid of 7 in rows of 3
    Component {
        id: gridComp
        Item {
            id: gridRoot
            width: 384; height: 384
            property alias agent: agent
            GridView {
                x: 42; y: 42; width: 300; height: 300
                cellWidth: 100; cellHeight: 100
                model: 7
                delegate: Item {
                    width: 100; height: 100
                    Text { anchors.centerIn: parent; text: "App " + index; color: "white" }
                    MouseArea { anchors.fill: parent }
                }
            }
            ScreenReaderAgent { id: agent; root: gridRoot }
        }
    }

    // R12: a pager of three pages
    Component {
        id: pagerComp
        Item {
            id: pagerRoot
            width: 384; height: 384
            property alias agent: agent
            ListView {
                id: pv
                anchors.fill: parent
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                clip: true
                model: 3
                delegate: Item {
                    width: pv.width; height: pv.height
                    Text { anchors.centerIn: parent; text: "Page " + index; color: "white" }
                }
            }
            ScreenReaderAgent { id: agent; root: pagerRoot }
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

        // R12: a picker column (TalkBack's NumberPicker: Compose's Role.ValuePicker): its value, the click label of
        // stock's Material 3 Picker and the input focus of the column being set
        function test_18_picker() {
            var s = createTemporaryObject(pickerComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.focusOn(s.group.pickerAt(0))
            compare(n.role, "picker")
            compare(n.name, "Hour")
            compare(n.description, "07", "the value")
            compare(n.clickable, true)
            compare(n.inputFocused, true, "the column being set")
            compare(n.clickLabel, "Select the value")
            n = a.focusOn(s.group.pickerAt(1))
            compare(n.name, "Minute")
            compare(n.description, "30")
            compare(n.inputFocused, false)
            compare(n.clickLabel, "Adjust the value")
            verify(a.activate())
            tryCompare(s.group, "focusIndex", 1, 3000, "a double tap makes it the column being set")
            n = a.current()
            compare(n.inputFocused, true)
            compare(n.clickLabel, "Select the value")
        }

        // R12: the slider's segments are stock's Decrease and Increase when the application names nothing
        function test_19_slider_segment_names() {
            var s = createTemporaryObject(plainSliderComp, top)
            waitForRendering(s)
            var ns = names(s.agent.nodes())
            verify(ns.indexOf("Decrease") >= 0, JSON.stringify(ns))
            verify(ns.indexOf("Increase") >= 0, JSON.stringify(ns))
        }

        // R12: the Stepper's buttons say what they do (the Material 3 controls' Increase / Decrease) and step it
        function test_19b_stepper_buttons() {
            var s = createTemporaryObject(stepperComp, top)
            waitForRendering(s)
            var ns = s.agent.nodes()
            var inc = null
            for (var i = 0; i < ns.length; i++)
                if (ns[i].name === "Increase")
                    inc = ns[i]
            verify(inc !== null, JSON.stringify(names(ns)))
            compare(inc.role, "button")
            verify(names(ns).indexOf("Decrease") >= 0, JSON.stringify(names(ns)))
            s.agent.at(inc.x + inc.width / 2, inc.y + inc.height / 2)
            verify(s.agent.activate())
            compare(s.stepper.value, 6)
        }

        // R12: custom actions (SwipeToReveal's Clear, run by the agent, not a click) and click labels
        function test_20_custom_actions_and_labels() {
            var s = createTemporaryObject(actionsComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.next()
            compare(n.name, "Ann: See you at 6")
            compare(JSON.stringify(n.actions), JSON.stringify(["Clear"]))
            compare(n.clickLabel, "")
            verify(a.doAction(0))
            compare(s.cleared, 1)
            compare(s.opened, 0, "not a click")
            verify(!a.doAction(1), "no second action")
            n = a.next()
            compare(n.name, "Labelled")
            compare(n.clickLabel, "Open the message")
            compare(n.longClickLabel, "Edit")
            compare(JSON.stringify(n.actions), "[]")
            verify(!a.doAction(0))
        }

        // R12: the edit box's editing actions (TalkBack on Wear: Move cursor to beginning / end) need the input
        // focus and a text
        function test_21_editing() {
            var s = createTemporaryObject(editComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.focusOn(s.input)
            compare(n.role, "editbox")
            compare(n.inputFocused, false)
            compare(n.editing, false, "no input focus: no editing actions")
            verify(!a.edit("start"))
            s.input.forceActiveFocus()
            s.input.cursorPosition = 5
            n = a.current()
            compare(n.inputFocused, true)
            compare(n.editing, true)
            verify(a.edit("start"))
            compare(s.input.cursorPosition, 0)
            verify(a.edit("end"))
            compare(s.input.cursorPosition, 11)
            verify(!a.edit("middle"))
            s.input.text = ""
            compare(a.current().editing, false, "no text: none")
        }

        // R12: a grid's items say their row and column (Android's CollectionItemInfo of a grid)
        function test_22_grid() {
            var s = createTemporaryObject(gridComp, top)
            waitForRendering(s)
            var ns = s.agent.nodes()
            compare(ns.length, 7)
            compare(ns[4].name, "App 4")
            verify(ns[4].grid !== "")
            compare(ns[4].gridRow, 1)
            compare(ns[4].gridColumn, 1)
            compare(ns[4].gridRows, 3)
            compare(ns[4].gridColumns, 3)
            compare(ns[4].listIndex, -1, "a grid is not a list")
            compare(ns[6].gridRow, 2)
            compare(ns[6].gridColumn, 0)
            compare(ns[0].grid, ns[6].grid, "the same grid")
        }

        // R12: a pager's pages (a ListView snapping one item at a time; not a list)
        function test_23_pager() {
            var s = createTemporaryObject(pagerComp, top)
            waitForRendering(s)
            var a = s.agent
            var n = a.next()
            compare(n.name, "Page 0")
            verify(n.pager !== "")
            compare(n.pageIndex, 0)
            compare(n.pageCount, 3)
            compare(n.pagerVertical, false)
            compare(n.list, "", "a pager is not a list")
            compare(n.listIndex, -1)
            n = a.next()
            compare(n.name, "Page 1", "the pager went on")
            compare(n.pageIndex, 1)
            compare(n.scrolled, true)
        }

        // R12: the Scroll reading control (a page on or back, the focus on the first node it brought) and the
        // position of the view (the two-finger scroll's tone)
        function test_24_page_and_position() {
            var s = createTemporaryObject(listComp, top)
            waitForRendering(s)
            var a = s.agent
            compare(a.position(), 0, "at the start")
            compare(a.next().name, "Item 0")
            var n = a.page(1)
            compare(n.scrolled, true)
            verify(n.listIndex >= 4, "a node the page brought: " + n.name)
            verify(n.scrollPercent > 0)
            compare(a.position(), n.scrollPercent)
            for (var i = 0; i < 20 && n.edge !== true; i++)
                n = a.page(1)
            compare(n.edge, true, "the end")
            compare(a.position(), 100)
            n = a.page(-1)
            compare(n.scrolled, true)
            verify(a.position() < 100)
            var l = createTemporaryObject(layerComp, top)
            compare(l.agent.position(), -1, "no view")
            compare(l.agent.page(1).edge, true)
        }

        // R12: the focused item's value changed by other means (a picker turned): the agent says so (focusTextChanged,
        // the bus's Changed), only for the item in focus
        function test_25_focus_text_changed() {
            var s = createTemporaryObject(pickerComp, top)
            waitForRendering(s)
            var a = s.agent
            var spy = createTemporaryObject(spyComp, top, { target: a, signalName: "focusTextChanged" })
            var p0 = s.group.pickerAt(0), p1 = s.group.pickerAt(1)
            a.focusOn(p0)
            p0.selectedOption = 9
            compare(spy.count, 1)
            compare(a.current().description, "09")
            p1.selectedOption = 31
            compare(spy.count, 1, "not the column in focus")
            a.focusOn(p1)
            p0.selectedOption = 10
            compare(spy.count, 1, "the focus moved: the first column no more")
            p1.selectedOption = 32
            compare(spy.count, 2)
            a.clear()
            p1.selectedOption = 33
            compare(spy.count, 2, "no focus: nothing")
        }

        // R12: TalkBack's scroll position (ScrollPositionInterpreter): the items that show of the view in focus, and a
        // pager's page
        function test_26_scroll_range() {
            var s = createTemporaryObject(listComp, top)
            waitForRendering(s)
            var a = s.agent
            a.next()
            var r = a.scrollRange()
            compare(r.from, 0)
            compare(r.to, 4, "80 px rows in 384 px: 0 to 4 show")
            compare(r.count, 30)
            compare(r.pager, false)
            a.page(1)
            r = a.scrollRange()
            verify(r.from > 0, JSON.stringify(r))
            verify(r.to - r.from >= 4 && r.to - r.from <= 5, "the rows that show, cut ones too: " + JSON.stringify(r))
            var p = createTemporaryObject(pagerComp, top)
            waitForRendering(p)
            p.agent.next()
            p.agent.next()
            r = p.agent.scrollRange()
            compare(r.pager, true)
            compare(r.pageIndex, 1)
            compare(r.pageCount, 3)
            var l = createTemporaryObject(layerComp, top)
            compare(JSON.stringify(l.agent.scrollRange()), "{}", "no view")
        }

        // R15: the focused switch toggled (the reader's double tap, or anything else): focusTextChanged, so the reader
        // says its new state (TalkBack: EventTypeViewClickedFeedbackRule, the checked content change); not another one
        function test_27_checked_changed() {
            var s = createTemporaryObject(switchComp, top)
            waitForRendering(s)
            var a = s.agent
            var spy = createTemporaryObject(spyComp, top, { target: a, signalName: "focusTextChanged" })
            var n = a.focusOn(s.sw)
            compare(n.role, "switch")
            compare(n.checked, true)
            verify(a.activate())
            tryCompare(s.sw, "checked", false, 3000, "the double tap toggles it")
            compare(spy.count, 1)
            compare(a.current().checked, false)
            s.other.checked = true
            compare(spy.count, 1, "not the switch in focus")
            a.clear()
            s.sw.checked = true
            compare(spy.count, 1, "no focus: nothing")
        }

        // R15: the Stepper's + and - carry its value (stock's Stepper is one range node whose state is its value): said
        // with them, and its change after a double tap is the focused node's
        function test_28_stepper_value() {
            var s = createTemporaryObject(stepperComp, top)
            waitForRendering(s)
            var a = s.agent
            var ns = a.nodes()
            var inc = null
            for (var i = 0; i < ns.length; i++)
                if (ns[i].name === "Increase")
                    inc = ns[i]
            verify(inc !== null)
            compare(inc.description, "5")
            var spy = createTemporaryObject(spyComp, top, { target: a, signalName: "focusTextChanged" })
            a.at(inc.x + inc.width / 2, inc.y + inc.height / 2)
            verify(a.activate())
            compare(s.stepper.value, 6)
            verify(spy.count >= 1)
            compare(a.current().description, "6")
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
