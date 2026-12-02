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
    \qmltype SwitchButton
    \inqmlmodule org.asteroid.controls

    \brief The Wear OS switch row: a button with a \l Switch whose checked
    state lays a gradient over the row.

    The Wear OS 6 emulator (Settings S18-b, S20, S20-b, S21, S23, S23-b,
    S24; Alarm S29-b in Material 2):
    \list
    \li The container stays surfaceContainer; checked, the row's gradient
        (\l{Button}{checkedGradient}: primary from 0 at the top left to
        32.5 % at the bottom right, #35363D at x 30 and #636671 at x 355 on
        #2F3036) comes in on the slow effects spring (about 412 ms), and the
        label stays onSurface.
    \li Second line and icon primary ('Will turn on at 10%' #DBE2F9); the
        content colour (onSurface) in a Material 2 application.
    \li Disabled: the container stays, label, second line and icon
        #80868B (S23-b); a checked one keeps its gradient at 38 % (Wear
        Material 2 dims a disabled chip to ContentAlpha.disabled; no
        capture).
    \li The small switch (24 x 10 dp track, 14 dp thumb) in a 24 dp slot
        6 dp after the label and 14 dp from the end (its right end 28 px in
        from the row's end); its track lies translucent over the gradient.
    \li Padding 14/8/14/8 dp. Tapping toggles \l checked and plays the
        toggle haptic (TOGGLE_ON / TOGGLE_OFF) when the Haptics vocabulary
        has it.
    \endlist

    \qml
    SwitchButton { text: "Wi-Fi"; secondaryText: "Connected"; checked: true }
    \endqml
*/
Button {
    id: row

    /*! The switch is on. */
    property bool checked: false

    /*! Emitted after a tap changed \l checked. */
    signal toggled(bool checked)

    variant: "tonal"
    verticalPadding: Theme.space.m
    maximumLineCount: 3
    trailingWidth: Theme.size.switchTrackWidth

    // container, content, second line, icon
    readonly property var _colorTargets: {
        var content = !enabled ? Theme.color.disabledContentFlat : Theme.color.onSurface
        return [Theme.color.surfaceContainer,
            content,
            !enabled ? Theme.color.disabledContentFlat : _m2 ? content : Theme.color.primary,
            !enabled ? Theme.color.disabledContentFlat : _m2 ? content : Theme.color.primary]
    }
    // R23-D (p-motion WO-M6, motion row G6): the row's colours on stock's slow effects spring, 1.0/260
    // (COLOR_ANIMATION_SPEC = slowEffectsSpec: SwitchButtonKt.java:329-331), through Oklab as Compose's animateColorAsState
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
        var shown = Motion.colorList([containerColor, contentColor, secondaryContentColor, iconColor])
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

    // the gradient on the slow effects spring (stiffness 260, about 412 ms);
    // a disabled checked row at 38 %, as Wear Material 2 dims a disabled chip
    // (ContentAlpha.disabled; no capture)
    // (written by the spring below, which sets the first value as it is: no binding here)
    WearSpring {
        target: row
        property: "checkedGradient"
        to: row.checked ? (row.enabled ? 1 : Theme.alpha.disabledContent) : 0
        stiffness: Motion.standard.slowEffects.stiffness
        dampingRatio: 1.0
        visibilityThreshold: 0.001
    }

    // the slow effects spring: stiffness 260, about 412 ms
    readonly property int colorDuration: Motion.springDuration(Motion.standard.slowEffects.stiffness)

    Accessible.role: Accessible.Switch
    Accessible.checkable: true
    Accessible.checked: checked

    onClicked: {
        checked = !checked
        if (typeof Haptics.toggle === "function")
            Haptics.toggle()
        toggled(checked)
    }

    /*! The switch (for tests). */
    readonly property alias switchItem: _switch

    Switch {
        id: _switch
        anchors.centerIn: parent
        checked: row.checked
        enabled: row.enabled
        toggleOnClick: false
        // translucent over the row and its gradient, as stock
        containerColor: "transparent"
    }
}
