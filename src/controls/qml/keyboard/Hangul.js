/*
 * Copyright (C) 2026 eos
 * SPDX-License-Identifier: BSD-3-Clause
 */

.pragma library

/*
 * Korean on WearKeyboard: the 2-set (dubeolsik) keys type compatibility
 * jamo (U+3131-U+3163) and they compose into syllables as they are typed,
 * as stock Gboard's Korean keyboard does (wear_ime_ko.xml: WearKoreanIme,
 * inline_composing, HmmKorean2BulsikDecoderProcessor): a consonant then a
 * vowel make a syllable, a following consonant is its final, a vowel after
 * a final takes it to a new syllable (a double final gives its second
 * part), vowels and finals combine (ㅗ+ㅏ = ㅘ, ㄹ+ㄱ = ㄺ). Deleting while
 * a syllable is being written takes its last jamo off. The arithmetic is
 * Unicode's (chapter 3.12, Conjoining Jamo Behavior): a syllable is
 * U+AC00 + (initial x 21 + vowel) x 28 + final.
 */

var INITIALS = "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
var VOWELS = "ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ"
// index 0: no final
var FINALS = " ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ"
var VOWEL_PAIRS = { "ㅗㅏ": "ㅘ", "ㅗㅐ": "ㅙ", "ㅗㅣ": "ㅚ", "ㅜㅓ": "ㅝ", "ㅜㅔ": "ㅞ", "ㅜㅣ": "ㅟ", "ㅡㅣ": "ㅢ" }
var FINAL_PAIRS = { "ㄱㅅ": "ㄳ", "ㄴㅈ": "ㄵ", "ㄴㅎ": "ㄶ", "ㄹㄱ": "ㄺ", "ㄹㅁ": "ㄻ", "ㄹㅂ": "ㄼ", "ㄹㅅ": "ㄽ",
                    "ㄹㅌ": "ㄾ", "ㄹㅍ": "ㄿ", "ㄹㅎ": "ㅀ", "ㅂㅅ": "ㅄ" }
var BASE = 0xAC00

function _pair(map, whole) {
    for (var k in map) {
        if (map[k] === whole)
            return k
    }
    return ""
}

/* A jamo a key of the Korean keyboard types */
function isJamo(c) {
    return c.length === 1 && (INITIALS.indexOf(c) >= 0 || VOWELS.indexOf(c) >= 0 || FINALS.indexOf(c) > 0)
}
function isVowel(c) { return c.length === 1 && VOWELS.indexOf(c) >= 0 }
function isSyllable(c) {
    if (c.length !== 1)
        return false
    var n = c.charCodeAt(0)
    return n >= BASE && n <= 0xD7A3
}

function syllable(l, v, t) {
    return String.fromCharCode(BASE + (l * 21 + v) * 28 + (t || 0))
}
function parts(c) {
    var n = c.charCodeAt(0) - BASE
    return { l: Math.floor(n / 588), v: Math.floor((n % 588) / 28), t: n % 28 }
}

/*
 * The text that takes the place of prev (the character before the cursor,
 * still being written) when the jamo j is typed after it, or "" when j
 * does not join it (j is then typed on its own).
 */
function combine(prev, j) {
    if (!prev || prev.length !== 1 || !isJamo(j))
        return ""
    if (isSyllable(prev)) {
        var p = parts(prev)
        if (p.t === 0) {
            if (isVowel(j)) {
                var cv = VOWEL_PAIRS[VOWELS.charAt(p.v) + j]
                return cv ? syllable(p.l, VOWELS.indexOf(cv), 0) : ""
            }
            var ti = FINALS.indexOf(j)
            return ti > 0 ? syllable(p.l, p.v, ti) : ""
        }
        var fin = FINALS.charAt(p.t)
        if (!isVowel(j)) {
            var cf = FINAL_PAIRS[fin + j]
            return cf ? syllable(p.l, p.v, FINALS.indexOf(cf)) : ""
        }
        // a vowel takes the final (its second part) to a new syllable
        var two = _pair(FINAL_PAIRS, fin)
        var keep = two ? FINALS.indexOf(two.charAt(0)) : 0
        var moved = two ? two.charAt(1) : fin
        var li = INITIALS.indexOf(moved)
        if (li < 0)
            return ""
        return syllable(p.l, p.v, keep) + syllable(li, VOWELS.indexOf(j), 0)
    }
    if (isVowel(j)) {
        var l = INITIALS.indexOf(prev)
        if (l >= 0)
            return syllable(l, VOWELS.indexOf(j), 0)
        var pv = VOWEL_PAIRS[prev + j]
        return pv ? pv : ""
    }
    return ""
}

/*
 * prev without the jamo typed last: a syllable loses its final (the
 * second part of a double one), else its vowel's second part, else its
 * vowel (the initial is left); a lone jamo goes ("" ).
 */
function backspace(prev) {
    if (!prev || prev.length !== 1)
        return ""
    if (isSyllable(prev)) {
        var p = parts(prev)
        if (p.t > 0) {
            var two = _pair(FINAL_PAIRS, FINALS.charAt(p.t))
            return syllable(p.l, p.v, two ? FINALS.indexOf(two.charAt(0)) : 0)
        }
        var vv = _pair(VOWEL_PAIRS, VOWELS.charAt(p.v))
        if (vv)
            return syllable(p.l, VOWELS.indexOf(vv.charAt(0)), 0)
        return INITIALS.charAt(p.l)
    }
    var pv = _pair(VOWEL_PAIRS, prev)
    return pv ? pv.charAt(0) : ""
}
