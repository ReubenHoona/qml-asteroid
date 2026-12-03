/*
 * Copyright (C) 2020 Darrel Griët <idanlcontact@gmail.com>
 * Copyright (C) 2016 Florent Revest <revestflo@gmail.com>
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU Lesser General Public License as
 * published by the Free Software Foundation, either version 2.1 of the
 * License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import QtQuick
import org.asteroid.controls

/*!
    \qmltype Switch
    \inqmlmodule org.asteroid.controls

    \brief The Wear OS switch: the small switch of the Wear OS 6 emulator.

    The Wear OS 6 emulator (BP2A.250605; Settings S18-b, S20-b, S21, S23,
    S24 and the Clock's alarm list S29-b, S29-d, measured from the PNGs):
    \list
    \li A fully round 24 x 10 dp track (48 x 20 px) and a 14 dp (28 px)
        thumb that fills the track ends: its centre 7 dp (14 px) from the
        start of the track when off and 17 dp (34 px) when on, so it stands
        4 px over the track above and below. No border, no tick.
    \li A shadow under the thumb: black at 20 %, 1 dp lower (the 2 px
        crescent under every stock thumb, 20 % darker than the row).
    \li Material 3 (Settings): on, the thumb tertiary #D4C7FF and the track
        tertiary at 38 % (#8985A1 on the checked row's gradient); off, the
        thumb #8B8B8F and the track onSurface at 38 % (#74757C on #2F3036).
    \li Material 2 (\l{Theme}{Theme.materialVersion} 2, the Alarm list): on,
        the thumb secondary #FDE293 and the track secondary at 38 %
        (#8A8164 on the #454648 segment); off, the thumb #999999 and the
        track onSurface at 38 % (#8B8C8D on #454648).
    \li Disabled: thumb and track onSurface at 12 %, no shadow.
    \li The thumb slides and grows on the fast effects spring (stiffness
        1400, about 177 ms); the thumb and track colours follow on stock's
        colour spring, the slow effects spring (stiffness 260, about
        412 ms), through Oklab (\l colorSpring).
    \endlist

    The track's 38 % lies over \l containerColor, the fill under the switch
    (surfaceContainer by default; a row passes its own). With
    \c "transparent" the track is drawn translucent over whatever is under
    the switch, as stock does on the checked row's gradient.

    The control is 24 x 14 dp (48 x 28 px, the implicit size). Tapping it
    toggles \l checked, as before; in a row, use \l SwitchButton.

    \qml
    Switch { checked: true }
    \endqml
*/
Item {
    id: control

    /*! The switch is on. */
    property bool checked: false
    /*! Toggle on tap (off when a row handles the taps). */
    property bool toggleOnClick: true
    /*! The fill under the switch, which the track's 38 % lies over:
        surfaceContainer; "transparent" for a translucent track. */
    property color containerColor: Theme.color.surfaceContainer
    /*! Animation progress, 0 (off) to 1 (on). */
    // (written by the spring below, which sets the first value as it is: no binding here)
    property real progress: 0
    // on the fast effects spring itself, 1.0/1400 (SwitchButtonKt.java:144, motion G5 G6): toggled again
    // mid-way, it keeps its speed
    WearSpring {
        target: control
        property: "progress"
        to: control.checked ? 1 : 0
        stiffness: Motion.standard.fastEffects.stiffness
        dampingRatio: 1.0
        visibilityThreshold: 0.001
    }

    function _a(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    // a translucent colour laid over the container (as it is, translucent, without one)
    function _over(c) { return containerColor.a > 0 ? Qt.tint(containerColor, c) : c }

    readonly property bool _m2: Theme.materialVersion === 2

    readonly property real trackWidth: Theme.size.switchTrackWidth
    readonly property real trackHeight: Theme.size.switchTrackHeight
    readonly property real borderWidth: Theme.size.switchTrackBorder
    readonly property real thumbSize: Theme.size.switchThumbOff + (Theme.size.switchThumbOn - Theme.size.switchThumbOff) * progress
    /*! Thumb centre from the start of the track: 7 dp off, 17 dp on (the
        thumb fills the track ends). */
    readonly property real thumbCenter: thumbSize / 2 + (trackWidth - thumbSize) * progress

    /*! The on colour: tertiary (Material 3) or secondary (Material 2). */
    readonly property color onColor: _m2 ? Theme.color.secondary : Theme.color.tertiary
    /*! The off thumb: #8B8B8F (Material 3, S20-b, S24) or #999999 (Material 2, S29-d). */
    readonly property color offThumbColor: _m2 ? "#999999" : "#8B8B8F"

    readonly property color _disabled: _a(Theme.color.onSurface, 0.12)
    // R26-B (p-motion WO-M6, motion row G6): stock animates the switch's thumb and track colours as selection colours
    // (SwitchButtonKt$$ExternalSyntheticLambda4.java:26,46: animateSelectionColor on COLOR_ANIMATION_SPEC, the slow
    // effects spring 1.0/260, SwitchButtonKt.java:330-331), each through Oklab as animateColorAsState; only the thumb's
    // slide and size run on the fast effects spring (progress, SwitchButtonKt.java:144). (Before: the colours mixed in
    // sRGB with progress, done in 177 ms.) The spring moves the translucent track colour (38 %, 12 % disabled); it is
    // laid over containerColor where it is drawn, so a change of the fill under the switch shows at once.
    /*! The colours the switch goes to: [track (translucent), thumb]. */
    readonly property var _colorTargets: [
        enabled ? _a(checked ? onColor : Theme.color.onSurface, 0.38) : _disabled,
        enabled ? (checked ? onColor : offThumbColor) : _disabled]
    /*! The colours' spring (slow effects: stiffness 260, damping 1). */
    readonly property alias colorSpring: _colorSpring
    property var _colorFrom: null
    property var _colorTo: null
    property real _colorT: 1
    WearSpring {
        id: _colorSpring
        target: control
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
        var shown = Motion.colorList([_shownColor(0), _shownColor(1)])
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
    /*! The track and thumb colours now (the track over \l containerColor
        while enabled; a disabled track stays translucent). */
    readonly property color trackColor: enabled ? _over(_shownColor(0)) : _shownColor(0)
    readonly property color thumbColor: _shownColor(1)

    implicitWidth: trackWidth
    implicitHeight: Theme.size.switchThumbOn
    width: implicitWidth
    height: implicitHeight

    /*! The thumb, for tests. */
    readonly property Item _thumb: thumb
    /*! The track, for tests. */
    readonly property Item _track: track

    Accessible.role: Accessible.Switch
    Accessible.checkable: true
    Accessible.checked: checked
    // in a row (SwitchButton, a list item) the row is the screen reader node, not the switch
    Accessible.ignored: !toggleOnClick

    Rectangle {
        id: track
        width: control.trackWidth
        height: control.trackHeight
        anchors.centerIn: parent
        radius: height / 2
        color: control.trackColor
        border.width: control.borderWidth
        border.color: color

        Rectangle {
            id: shadow
            visible: control.enabled
            x: thumb.x
            y: thumb.y + Theme.dp(1)
            width: thumb.width
            height: width
            radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.2)
        }

        Rectangle {
            id: thumb
            width: control.thumbSize
            height: width
            radius: width / 2
            // from the start of the track: the right in a right to left layout
            x: control.LayoutMirroring.enabled ? track.width - control.thumbCenter - width / 2
                                               : control.thumbCenter - width / 2
            y: (track.height - height) / 2
            color: control.thumbColor
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: control.toggleOnClick
        onClicked: control.checked = !control.checked
    }
}
