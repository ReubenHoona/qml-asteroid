/*
 * Copyright (C) 2026 Reuben Horner
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as
 * published by the Free Software Foundation, either version 2.1 of the
 * License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU Lesser General Public License for more details.
 *
 * You should have received a copy of the GNU Lesser General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import QtQuick
import org.asteroid.controls

/*!
    \qmltype RadioButton
    \inqmlmodule org.asteroid.controls

    \brief The Wear OS radio row: one choice of a list.

    Stock (RadioButtonTokens.java:36-66, RadioButtonKt.java:348-352,423):
    \list
    \li Selected: container primaryContainer, label onPrimaryContainer, second
        line at 90 %, icon primary. Unselected: surfaceContainer / onSurface /
        onSurfaceVariant. Disabled: container onSurface 12 %, content 38 %,
        control 12 %.
    \li Padding 14/8/14/8 dp; the control in a 32 x 24 dp slot 6 dp after the
        label.
    \li Ring 20 dp outside, 2 dp stroke: primary when selected, outline when
        not. Dot 10 dp in primary, growing with the fast effects spring
        (about 177 ms); unselected, it shrinks and fades out on that spring.
        The ring and dot colours change on the row's colour spring (slow
        effects, about 412 ms), as the row's own colours.
    \li A tap selects (never unselects) and plays the select haptic
        (CONTEXT_CLICK) when the Haptics vocabulary has it.
    \endlist

    In a Material 2 application (\l{Theme}{Theme.materialVersion} 2) the
    row is a Wear Material 2 toggle chip, as \l SwitchButton there: the
    container stays surfaceContainer with the checked gradient
    (\l{Button}{checkedGradient}), label, second line and icon onSurface
    (#80868B disabled); ring and dot secondary when selected, onSurface at
    60 % when not. No emulator capture shows a radio row, so the Material 3
    row keeps the CP3A look.
*/
Button {
    id: row

    /*! This choice is selected. */
    property bool checked: false
    /*! Dot scale, 0 to 1. */
    // (written by the spring below, which sets the first value as it is: no binding here)
    property real dotScale: 0
    // on the fast effects spring itself, 1.0/1400 (RadioButtonKt.java:423 fastEffectsSpec, motion G5 G6): toggled again
    // mid-way, it keeps its speed
    WearSpring {
        target: row
        property: "dotScale"
        to: row.checked ? 1 : 0
        stiffness: Motion.standard.fastEffects.stiffness
        dampingRatio: 1.0
        visibilityThreshold: 0.001
    }

    variant: "tonal"
    verticalPadding: Theme.space.m
    maximumLineCount: 3
    trailingWidth: Theme.dp(32)

    // container, content, second line, icon, ring and dot
    // R26-B (p-motion WO-M6, motion row G6): the ring and the dot are selection colours as well
    // (RadioButtonKt$$ExternalSyntheticLambda2.java:21: selected/unselected control colour through
    // animateSelectionColor on COLOR_ANIMATION_SPEC; SelectionControlsKt.java:89-90 and
    // SelectionControlsKt$$ExternalSyntheticLambda2.java:33,36 draw the ring and the dot with it),
    // so they go on the row's colour spring. (Before: they changed at once.)
    readonly property var _colorTargets: {
        var content = _m2 ? (enabled ? Theme.color.onSurface : Theme.color.disabledContentFlat)
            : !enabled ? _a(Theme.color.onSurface, Theme.alpha.disabledContent)
            : checked ? Theme.color.onPrimaryContainer : Theme.color.onSurface
        return [_m2 ? Theme.color.surfaceContainer
                : !enabled ? _a(Theme.color.onSurface, Theme.alpha.disabledContainer)
                : checked ? Theme.color.primaryContainer : Theme.color.surfaceContainer,
            content,
            _m2 ? content
                : !enabled ? _a(Theme.color.onSurface, Theme.alpha.disabledContent)
                : checked ? _a(Theme.color.onPrimaryContainer, Theme.alpha.secondaryOnChecked) : Theme.color.onSurfaceVariant,
            _m2 ? content
                : !enabled ? _a(Theme.color.onSurface, Theme.alpha.disabledContent) : Theme.color.primary,
            controlColor]
    }
    // R23-D (p-motion WO-M6, motion row G6): the row's colours on stock's slow effects spring, 1.0/260
    // (COLOR_ANIMATION_SPEC = slowEffectsSpec: RadioButtonKt.java:443-445), through Oklab as Compose's animateColorAsState
    // (ColorVectorConverterKt$ColorToVector$1$1.java:15); a change in the middle goes on from the colours
    // shown, keeping their speed (Motion.colorRetargetVelocity). _colorTargets: the colours to go to.
    /*! The colours' spring (slow effects: stiffness 260, damping 1). */
    readonly property alias colorSpring: _colorSpring
    property var _colorFrom: null
    property var _colorTo: null
    property real _colorT: 1
    WearSpring {
        id: _colorSpring
        target: row
        property: "_colorT"
        stiffness: Motion.standard.slowEffects.stiffness
        dampingRatio: Motion.standard.slowEffects.dampingRatio
        visibilityThreshold: 0.001
    }
    function _shownColor(i) {
        return _colorTo ? Motion.mixColor(_colorFrom[i], _colorTo[i], _colorT) : _colorTargets[i]
    }
    on_ColorTargetsChanged: {
        if (!_colorTo)
            return
        var shown = Motion.colorList([containerColor, contentColor, secondaryContentColor, iconColor, shownControlColor])
        var v = Motion.colorRetargetVelocity(_colorFrom, _colorTo, shown, _colorTargets, _colorSpring.velocity)
        _colorFrom = shown
        _colorTo = Motion.colorList(_colorTargets)
        _colorSpring.snapTo(0)
        _colorSpring.animateTo(1, v)
    }
    Component.onCompleted: {
        _colorFrom = Motion.colorList(_colorTargets)
        _colorTo = _colorFrom
    }
    containerColor: _shownColor(0)
    contentColor: _shownColor(1)
    secondaryContentColor: _shownColor(2)
    iconColor: _shownColor(3)
    // Material 2: the checked gradient on the slow effects spring, as SwitchButton
    // (38 % when disabled)
    WearSpring {
        target: row
        property: "checkedGradient"
        to: row._m2 && row.checked ? (row.enabled ? 1 : Theme.alpha.disabledContent) : 0
        stiffness: Motion.standard.slowEffects.stiffness
        dampingRatio: 1.0
        visibilityThreshold: 0.001
    }
    /*! Ring and dot colour of the state (Material 2: secondary selected, onSurface 60 % not). */
    readonly property color controlColor: !enabled ? _a(Theme.color.onSurface, 0.12)
        : checked ? (_m2 ? Theme.color.secondary : Theme.color.primary)
        : _m2 ? _a(Theme.color.onSurface, 0.6) : Theme.color.outline
    /*! The ring and dot colour now: \l controlColor on the colour spring. */
    readonly property color shownControlColor: _shownColor(4)
    /*! The dot's opacity: 1, and the dot scale while it goes out (stock
        multiplies its alpha by the progress when unselected:
        SelectionControlsKt.java:92-94 and $$ExternalSyntheticLambda2.java:35-36). */
    readonly property real dotOpacity: checked ? 1 : dotScale

    readonly property int colorDuration: Motion.springDuration(Motion.standard.slowEffects.stiffness)

    Accessible.role: Accessible.RadioButton
    Accessible.checkable: true
    Accessible.checked: checked

    onClicked: {
        if (!checked) {
            checked = true
            if (typeof Haptics.select === "function")
                Haptics.select()
        }
    }

    /*! The ring and the dot (for tests). */
    readonly property Item _ring: ring
    readonly property Item _dot: dot

    Item {
        anchors.centerIn: parent
        width: Theme.dp(32)
        height: Theme.dp(24)
        Rectangle {
            id: ring
            anchors.centerIn: parent
            width: Theme.size.radio
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Theme.size.radioStroke
            border.color: row.shownControlColor
        }
        Rectangle {
            id: dot
            anchors.centerIn: parent
            width: Theme.size.radioDot
            height: width
            radius: width / 2
            color: row.shownControlColor
            scale: row.dotScale
            opacity: row.dotOpacity
            visible: row.dotScale > 0
        }
    }
}
