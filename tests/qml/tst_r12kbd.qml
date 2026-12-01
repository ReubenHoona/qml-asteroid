// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R12 C-08: WearKeyboard for the screen reader (ScreenReaderAgent over it), as TalkBack reads Gboard on Wear OS:
// - the keys that type a character are the lift-to-type keys (TalkBack's default typing preference: "Hold finger
//   to select letter key, then lift. Double-tap for other keys.");
// - the other keys (delete, shift, space, voice, emoji, the page keys, the action key) are buttons named with
//   Gboard's content descriptions (ime_common_delete, shift_key_content_desc, space_key_content_desc, ...), typed
//   with a double tap (the agent's activation: a tap at their middle).
// No dconf is written (KeyboardLanguages._store false); the system language is en_GB.
import QtQuick
import QtTest
import org.asteroid.controls

TestCase {
    id: tc
    name: "R12Kbd"
    when: windowShown
    visible: true
    width: 384
    height: 384

    Item { id: host; anchors.fill: parent }
    Component { id: kbc; WearKeyboard { anchors.fill: parent } }
    Component { id: agentc; ScreenReaderAgent { } }
    property var kb: null
    property var agent: null

    function init() {
        KeyboardLanguages._store = false
        KeyboardLanguages._followsSystem = false
        KeyboardLanguages.systemLocale = "en_GB"
        KeyboardLanguages._chosenValue = []
        KeyboardLanguages._currentValue = ""
    }
    function cleanup() {
        if (agent) {
            agent.destroy()
            agent = null
        }
        if (kb) {
            kb.destroy()
            kb = null
        }
    }
    function open(props) {
        kb = kbc.createObject(host, props || {})
        var k0 = kb
        tryVerify(function () { return k0.opacity === 1 && k0._slide === 0 }, 8000, "open animation done")
        agent = agentc.createObject(tc, { root: host })
        waitForRendering(host)
        return kb
    }
    function find(ns, name) {
        for (var i = 0; i < ns.length; i++)
            if (ns[i].name === name)
                return ns[i]
        return null
    }

    function test_1_named_keys() {
        open({ displayOn: true })
        var ns = agent.nodes()
        var names = ns.map(function (n) { return n.name })
        var del = find(ns, "Delete")
        verify(del !== null, JSON.stringify(names))
        compare(del.role, "button")
        compare(del.clickable, true)
        compare(del.key, false, "double-tapped, not typed on lift")
        verify(find(ns, "Shift") !== null || find(ns, "Shift enabled") !== null, JSON.stringify(names))
        verify(find(ns, "Space") !== null, JSON.stringify(names))
        verify(find(ns, "Symbol keyboard") !== null, "the ?123 key: " + JSON.stringify(names))
        verify(find(ns, "?123") === null, "its label is not a node of its own")
        verify(find(ns, "Close keyboard") !== null, "the action key with nothing typed: " + JSON.stringify(names))
        var q = find(ns, "q") || find(ns, "Q")
        verify(q !== null, JSON.stringify(names))
        compare(q.key, true, "a letter key types on lift")
        compare(q.role, "")
    }

    function test_2_states_and_activation() {
        open({ displayOn: true, text: "Hi", actionKey: "send" })
        var ns = agent.nodes()
        verify(find(ns, "Send") !== null, "the action key with text: its action")
        var del = find(ns, "Delete")
        agent.at(del.x + del.width / 2, del.y + del.height / 2)
        verify(agent.activate())
        tryCompare(kb, "text", "H", 3000, "a double tap on Delete deletes")
        var shift = find(agent.nodes(), "Shift") || find(agent.nodes(), "Shift enabled")
        verify(shift !== null)
        kb.shift = 1
        verify(find(agent.nodes(), "Shift enabled") !== null)
        kb.shift = 2
        verify(find(agent.nodes(), "Caps lock enabled") !== null)
    }
}
