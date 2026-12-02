// Copyright (C) 2026 eos
// SPDX-License-Identifier: BSD-3-Clause
//
// R21-A: voice typing in the keyboard's language, and the microphone fault.
//  - p-voice WO-2 (V-46): Gboard's voice input follows the keyboard language; for a language it does not take
//    the microphone key is drawn off ("Voice typing disabled", voice_input_disabled_key_content_desc) and a press
//    shows "Voice input not supported for %1" (voice_input_unavailable_for_language_title; Gboard cro.java:650-659,
//    xe.java:102-104) instead of listening. The watch's recogniser says what it takes (asteroid-assistant
//    Languages(): ["en"]), asked once in the program; the keyboard asks at its opening only when the assistant runs
//    anyway. A voice screen opened by itself never recognises English into a German field either.
//  - p-voice WO-9 (V-44): a microphone that fails (the assistant's "mic", btsyncd's "source") shows Gboard's
//    audio_input_error_title (cje.java:270-280), not "Voice input is unavailable".
// Needs the D-Bus double (mocks/: Nemo.DBus + VoiceTest.Backend). Nothing listens, nothing is played: the
// failed and refused paths never reach the voice screen's "ready" (its start tone).
// run-qemu: mocks icons
import QtQuick
import QtTest
import org.asteroid.controls
import VoiceTest

Item {
    id: top
    width: 384
    height: 384

    Rectangle {
        anchors.fill: parent
        color: "#000000"
    }
    Item {
        id: host
        anchors.fill: parent
    }

    TestCase {
        id: tc
        name: "R21Voice"
        when: windowShown

        readonly property string micError: "Oh no! There seems to be a issue with microphone. Continue with text reply instead."

        function init() {
            Backend.reset()
            // the program asks once: each test starts with nothing known
            KeyboardLanguages.voiceLanguages = null
        }
        function cleanup() {
            for (var i = host.children.length - 1; i >= 0; i--)
                host.children[i].destroy()
            wait(0)
        }
        function voice(props) {
            return Qt.createQmlObject('import QtQuick; import org.asteroid.controls; VoiceInput { anchors.fill: parent; '
                                      + props + ' }', host)
        }
        function keyboard(props) {
            return Qt.createQmlObject('import QtQuick; import org.asteroid.controls; WearKeyboard { anchors.fill: parent; '
                                      + props + ' }', host)
        }
        function unsupported(tag) { return "Voice input not supported for " + KeyboardLanguages.name(tag) }

        /* ---- WO-2: the keyboard ---- */

        function test_01_keyboard_language_not_taken() {
            var kb = keyboard('language: "de-DE"')
            wait(400)   // the keyboard's 200 ms fade in
            verify(kb._dictationAvailable, "the assistant is installed")
            compare(Backend.count("Languages"), 0, "the assistant does not run: not started just to ask")
            compare(kb._keyName({ t: "mic" }), "Use voice typing", "not known yet: the key as ever")
            var n = findChild(kb, "keyboardNotice")
            verify(n !== null && !n.visible)
            kb.showVoice()
            compare(Backend.count("Languages"), 1, "asked at the press")
            verify(n.visible, "stock's notice")
            compare(findChild(kb, "keyboardNoticeText").text, unsupported("de-DE"))
            verify(!kb._voiceOpen, "no voice screen")
            compare(Backend.count("Dictate"), 0, "nothing recognised")
            compare(kb._keyName({ t: "mic" }), "Voice typing disabled", "the key drawn off")
            // the next press: known, not asked again
            var c = findChild(kb, "keyboardNoticeConfirm")
            mouseClick(c, c.width / 2, c.height / 2)
            verify(!n.visible, "the check closes it")
            kb.showVoice()
            verify(n.visible)
            compare(Backend.count("Languages"), 1)
        }
        function test_02_keyboard_language_taken() {
            var kb = keyboard('language: "en-GB"')
            wait(400)
            kb.showVoice()
            compare(Backend.count("Languages"), 1)
            verify(kb._voiceOpen, "English: the voice screen")
            wait(50)
            compare(Backend.count("Dictate"), 1)
            compare(kb._keyName({ t: "mic" }), "Use voice typing")
            verify(!findChild(kb, "keyboardNotice").visible)
        }
        function test_03_keyboard_look_when_the_assistant_runs() {
            Backend.assistantRunning = true
            var kb = keyboard('language: "fr-FR"')
            wait(400)
            compare(Backend.count("NameHasOwner"), 1)
            compare(Backend.count("Languages"), 1, "the assistant runs: asked at the opening")
            compare(kb._keyName({ t: "mic" }), "Voice typing disabled", "off before any press")
            // a language the recogniser takes, in the same program: the key is on again
            kb.language = "en-US"
            compare(kb._keyName({ t: "mic" }), "Use voice typing")
        }
        function test_04_keyboard_phone_recogniser_decides() {
            // a voice reply recognised by the phone (btsyncd, Settings > Voice recognition "phone"): its languages are
            // the phone's, so the keyboard asks nothing (the phone half is Gadgetbridge's)
            var kb = keyboard('language: "de-DE"; voiceEngine: "btsyncd"; voiceNotificationId: 5')
            wait(400)
            kb.voiceRecognition = "phone"
            kb.showVoice()
            compare(Backend.count("Languages"), 0)
            verify(kb._voiceOpen)
        }

        /* ---- WO-2: a voice screen on its own ---- */

        function test_10_voice_screen_language_not_taken() {
            var reached = []
            var v = voice('engine: "assistant"; language: "de-DE"')
            v.phaseChanged.connect(function () { reached.push(v.phase) })
            wait(50)
            compare(Backend.count("Languages"), 1)
            compare(Backend.count("Dictate"), 0, "never English into a German field")
            compare(v.phase, "failed")
            compare(v.errorCode, "unsupported-language")
            compare(v.shownText, unsupported("de-DE"))
            verify(reached.indexOf("ready") < 0, "no start tone")
            compare(Backend.inUse().length, 0, "the microphone not claimed")
            // the microphone button tries again: known now, not asked again, still not taken
            v.micTapped()
            wait(50)
            compare(Backend.count("Languages"), 1)
            compare(Backend.count("Dictate"), 0)
            compare(v.phase, "failed")
        }
        function test_11_voice_screen_follows_the_keyboard() {
            var v = voice('engine: "assistant"')
            compare(v.language, KeyboardLanguages.current, "the keyboard language in use")
            v.destroy()
            wait(0)
            Backend.reset()
            v = voice('engine: "assistant"; language: "en-AU"')
            wait(50)
            compare(Backend.count("Dictate"), 1, "English: dictation")
        }
        function test_12_btsyncd_on_the_watch() {
            var v = voice('engine: "btsyncd"; mode: "reply"; notificationId: 42; language: "de-DE"')
            wait(50)
            compare(Backend.count("Start"), 0, "the watch's recogniser would hear English")
            compare(v.shownText, unsupported("de-DE"))
        }
        function test_13_old_assistant_without_languages() {
            Backend.languagesUp = false
            var v = voice('engine: "assistant"; language: "de-DE"')
            wait(50)
            compare(Backend.count("Languages"), 1)
            compare(Backend.count("Dictate"), 1, "no answer: as before")
        }

        /* ---- WO-9: the microphone fails ---- */

        function test_20_mic_error() {
            var v = voice('engine: "assistant"; language: "en-GB"')
            wait(50)
            v.engineState(7, "starting")
            v.engineResult(7, '{"type":"error","code":"mic","text":"x"}')
            compare(v.phase, "failed")
            compare(v.shownText, tc.micError, "Gboard's audio_input_error_title")
            v.destroy()
            wait(0)
            v = voice('engine: "btsyncd"; mode: "reply"; notificationId: 3; language: "en-GB"')
            wait(50)
            v.engineError("source")
            compare(v.shownText, tc.micError, "btsyncd's microphone source")
            v.destroy()
            wait(0)
            // the other failures keep their texts
            v = voice('engine: "btsyncd"; mode: "reply"; notificationId: 3; language: "en-GB"')
            wait(50)
            v.engineError("no-phone")
            compare(v.shownText, v.unavailableText)
            v.destroy()
            wait(0)
            v = voice('engine: "assistant"; language: "en-GB"')
            wait(50)
            v.engineState(7, "starting")
            v.engineResult(7, '{"type":"error","code":"no-speech"}')
            compare(v.shownText, v.restartText)
        }
    }
}
