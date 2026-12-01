// Copyright (C) 2026 eos-mainline contributors
// SPDX-License-Identifier: BSD-3-Clause
//
// R16 C-controls: WordPredictor (C++, the keyboard's suggestions and glide words; before only "a list or none" per
// language was tested) on an invented list (r16words/r16.words, "word<TAB>size" lines): read in the background
// (available), isWord in any case, completions the likeliest first and at most count, one form a key (the lower
// case one), the case typed (Capital, ALL CAPS) and names keeping their capitals, a rare short capitalised entry
// ("Th") is not the word typed, a common word one letter off before a rare completion ("teh": the), a longer word
// typed as it begins ("lond": London before long), English contractions without the apostrophe (none in another
// language), UTF-8 words, glide candidates by first and last letter, a missing list.
import QtQuick
import QtTest
import org.asteroid.controls

Item {
    id: top
    width: 384
    height: 384

    Component {
        id: wpComp
        WordPredictor { }
    }

    TestCase {
        id: tc
        name: "R16Predictor"

        readonly property string list: Qt.resolvedUrl("r16words/r16.words").toString()

        function make(lang) {
            var p = createTemporaryObject(wpComp, top, { source: list, language: lang || "" })
            verify(p, "created")
            tryVerify(function () { return p.available }, 10000, "the list is read")
            return p
        }
        function startsAll(a, s) {
            for (var i = 0; i < a.length; i++)
                if (a[i].indexOf(s) !== 0) return false
            return true
        }
        function distinct(a) {
            var seen = {}
            for (var i = 0; i < a.length; i++) {
                var k = a[i].toLowerCase()
                if (seen[k]) return false
                seen[k] = true
            }
            return true
        }

        function test_01_is_word() {
            var p = make()
            verify(p.isWord("hello"))
            verify(p.isWord("HELLO"), "any case")
            verify(p.isWord("london"))
            verify(!p.isWord("hel"), "a beginning is not a word")
            verify(!p.isWord(""))
            verify(p.isWord("CAFÉ"), "UTF-8 upper case")
        }

        function test_02_completions() {
            var p = make()
            var r = p.suggest("hel", 3)
            compare(r.length, 3, JSON.stringify(r))
            verify(startsAll(r, "hel"), JSON.stringify(r))
            verify(distinct(r), JSON.stringify(r))
            verify(r.indexOf("helmet") < 0, "the rare one is the fourth: " + JSON.stringify(r))
            compare(p.suggest("hel", 1).length, 1)
            compare(p.suggest("", 3).length, 0)
            compare(p.suggest("hel", 0).length, 0)
            r = p.suggest("help", 3)
            compare(r[0], "help", "the word typed first: " + JSON.stringify(r))
        }

        function test_03_case() {
            var p = make()
            var r = p.suggest("Hel", 3)
            verify(r.length > 0)
            verify(startsAll(r, "Hel"), "a capital typed: " + JSON.stringify(r))
            r = p.suggest("HEL", 3)
            verify(r.length > 0)
            for (var i = 0; i < r.length; i++)
                compare(r[i], r[i].toUpperCase(), "ALL CAPS typed: " + JSON.stringify(r))
            r = p.suggest("Help", 3)
            compare(r[0], "Help")
            r = p.suggest("lon", 3)
            verify(r.indexOf("long") >= 0, JSON.stringify(r))
            verify(r.indexOf("Long") < 0, "one form a key, the lower case one: " + JSON.stringify(r))
            verify(r.indexOf("London") >= 0, "a name keeps its capital: " + JSON.stringify(r))
            r = p.suggest("ma", 3)
            verify(r.indexOf("may") >= 0 && r.indexOf("May") < 0, JSON.stringify(r))
            r = p.suggest("caf", 3)
            verify(r.indexOf("café") >= 0, "UTF-8 completion: " + JSON.stringify(r))
        }

        function test_04_typos_and_abbreviations() {
            var p = make()
            var r = p.suggest("teh", 3)
            compare(r[0], "the", "a common word one letter off first: " + JSON.stringify(r))
            r = p.suggest("lond", 3)
            compare(r[0], "London", "a longer word typed as it begins: " + JSON.stringify(r))
            verify(r.indexOf("long") > 0, JSON.stringify(r))
            r = p.suggest("th", 3)
            verify(r.indexOf("Th") < 0, "a rare short capitalised entry is not the word typed: " + JSON.stringify(r))
            compare(r[0], "the", JSON.stringify(r))
        }

        function test_05_contractions() {
            var p = make()
            var r = p.suggest("dont", 3)
            compare(r[0], "don't", JSON.stringify(r))
            compare(r[1], "dont", "the word typed after: " + JSON.stringify(r))
            r = p.suggest("Dont", 3)
            compare(r[0], "Don't", "in the case typed: " + JSON.stringify(r))
            r = p.suggest("im", 3)
            compare(r[0], "I'm", JSON.stringify(r))
            var d = make("de-DE")
            r = d.suggest("dont", 3)
            verify(r.indexOf("don't") < 0, "no English contraction in German: " + JSON.stringify(r))
            compare(r[0], "dont")
        }

        function test_06_glide_candidates() {
            var p = make()
            var g = p.glideCandidates("h", "o")
            verify(g.indexOf("hello") >= 0 && g.indexOf("hero") >= 0 && g.indexOf("halo") >= 0, JSON.stringify(g))
            for (var i = 0; i < g.length; i++) {
                compare(g[i].charAt(0).toLowerCase(), "h", JSON.stringify(g))
                compare(g[i].charAt(g[i].length - 1), "o", JSON.stringify(g))
            }
            compare(JSON.stringify(p.glideCandidates("h", "o", 5)), JSON.stringify(["hello"]), "at least five letters")
            g = p.glideCandidates("l", "n")
            verify(g.indexOf("London") >= 0, "names keep their capitals: " + JSON.stringify(g))
            g = p.glideCandidates("c", "e")
            verify(g.indexOf("café") < 0, "no key for é on a glide: " + JSON.stringify(g))
            g = p.glideCandidates("l", "g")
            verify(g.indexOf("long") >= 0 && g.indexOf("Long") < 0, "one form a key: " + JSON.stringify(g))
            compare(p.glideCandidates("", "o").length, 0)
            compare(p.glideCandidates("h", "o", 2, 24, 0).length, 0)
        }

        function test_07_missing_list() {
            var p = createTemporaryObject(wpComp, top, { source: "file:///nonexistent-r16/none.words" })
            wait(300)
            compare(p.available, false)
            compare(p.suggest("hel", 3).length, 0)
            compare(p.isWord("hello"), false)
            compare(p.glideCandidates("h", "o").length, 0)
        }
    }
}
