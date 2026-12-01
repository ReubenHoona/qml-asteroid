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
    \qmltype Picker
    \inqmlmodule org.asteroid.controls

    \brief One Wear OS Material 3 picker column (E15): the scroll wheel of
    the time, date and number pickers.

    Stock CP3A (androidx.wear.compose.material3 Picker, Settings decomp):
    \list
    \li Options repeat: the list holds many copies of the options and starts
        in the middle (PickerState.java:31-37, 100,000,000 items there; a
        smaller multiple here, which no hand reaches the end of). Set
        \l repeatItems false for a column that does not wrap (AM/PM, year).
    \li Option height 36 dp, spacing 4 dp: an 80 px pitch (\l pitch;
        TimePickerKt$$ExternalSyntheticLambda6.java:117-125, 181).
    \li numeralSmall (30 sp) with tabular digits.
    \li Options scale with their distance from the centre down to 0.45 at
        the edge, over a transition of 45 % of the half height, easing
        CubicBezier(0.25, 0, 0.75, 1), no alpha change (PickerKt.java:538-544;
        SpinnerDelegate does the sums).
    \li The top and bottom 33 % fade into the background (PickerKt.java:531).
    \li A fling ends on an option; a crown step glides to the next option in
        about 100 ms. The crown steps as stock's Picker: one option per detent
        turned slowly, up to 1.5 per detent spun fast, at most 2 per crown
        event (RotaryInput, \c rotarySnapSpeed).
    \li Focused column OnBackground (#ffffff), others SecondaryDim (#d1d4e1)
        in TimePicker (TimePickerTokens.java), PrimaryDim (#cdd4eb) in
        DatePicker (DatePickerTokens.java, DatePickerKt.java:97).
    \li No divider lines.
    \endlist

    For the Clock's Material 2 picker (\l PickerGroup under
    \c{Theme.materialVersion} 2) \l showNeighbours false draws only the
    selected option (an unfocused column), \l neighbourColor colours the
    options above and below it (they keep the scale and the fade), and
    \l optionWeight sets the options' weight (400 there).

    \qml
    Picker {
        anchors.fill: parent
        count: 60
        selectedOption: 30
        onSelectedOptionChanged: console.log(selectedOption)
    }
    \endqml

    A group of columns with a heading, focus and a confirm button is
    \l PickerGroup (\l TimePicker, \l DatePicker, \l NumberPicker).
*/
Item {
    id: picker

    /*! Number of options. */
    property int count: 1
    /*! The options repeat (wrap) as the column turns. */
    property bool repeatItems: true
    /*! The option at the centre, 0 .. count - 1. Setting it moves there at once. */
    property int selectedOption: 0
    /*! This column is the focused one of its group (colour, crown). */
    property bool focused: true
    /*! function(option) returning the option's text; null: two digits. */
    property var textFor: null
    /*! function(option) returning true for an option that cannot be picked
        now (a day past the month's end): drawn in OnSurface at 38 %. */
    property var invalidFor: null

    /*! Option height: 36 dp (72 px), the time and date pickers' numeralSmall
        line held to 36..48 dp. A plain Picker (NumberPicker) sizes the
        option to its text line instead. */
    property real optionHeight: Theme.dp(36)
    /*! Space between options: 4 dp (8 px) in the time and date pickers;
        stock Picker's own default is 0 (PickerKt.java:235-236). */
    property real optionSpacing: Theme.dp(4)
    /*! The option type role: numeralSmall (time, date); NumberPicker uses
        displaySmall. */
    property string role: "numeralSmall"
    /*! The option's OpenType features: tabular digits (TimePicker
        Lambda6.java:108); none for NumberPicker's plain Text. */
    property var fontFeatures: Theme.tabularNumerals
    /*! Option pitch: 80 px. */
    readonly property real pitch: optionHeight + optionSpacing
    /*! Share of the height that fades at the top and at the bottom. */
    property real gradientRatio: 0.33
    /*! Duration of the glide of one crown step (ms). */
    property int stepDuration: 100

    property color selectedColor: Theme.color.onBackground
    property color unselectedColor: Theme.color.secondaryDim
    property color invalidColor: Qt.rgba(Theme.color.onSurface.r, Theme.color.onSurface.g, Theme.color.onSurface.b, Theme.alpha.disabledContent)
    /*! The text colour of the column now. */
    readonly property color contentColor: focused ? selectedColor : unselectedColor
    /*! The colour of the options above and below the selected one (they
        keep their scale and fade): the column's colour. */
    property color neighbourColor: contentColor
    /*! Draw the options above and below the selected one; false: the
        selected option only (an unfocused column of the Material 2 picker). */
    property bool showNeighbours: true
    /*! The options' weight; 0: the role's (Label.weight). */
    property int optionWeight: 0
    /*! The Material 2 picker's neighbours (the Clock, S29-c): one pitch
        from the centre an option is drawn at this width and height scale
        (0.89 and 0.75), linearly in between, about its own centre, in place
        of the CP3A edge scaling; negative (the default): the CP3A scaling. */
    property real neighbourXScale: -1
    property real neighbourYScale: -1
    /*! The selected option's centre below the view's centre (px); the
        fades stay at the view's edges. */
    property real centerOffset: 0
    readonly property bool _flatScaling: neighbourXScale >= 0 && neighbourYScale >= 0

    /*! The view the crown turns (RotaryInput steps it). */
    readonly property alias view: _lv
    /*! A finger or a glide is moving the column. */
    readonly property bool scrolling: _lv.moving || _gliding.running

    /*! The column was tapped. */
    signal tapped()
    /*! A finger started to drag the column. */
    signal touched()

    /*! Copies of the options in the list (1 when they do not repeat). */
    readonly property int cycles: repeatItems ? Math.max(3, Math.floor(100000 / Math.max(1, count))) : 1

    /*! Moves to \a option, gliding when \a animate (as a crown step does). */
    function scrollToOption(option, animate) {
        if (count < 1)
            return
        option = Math.max(0, Math.min(count - 1, option))
        var idx = _indexFor(option)
        if (animate) {
            _lv.currentIndex = idx
        } else {
            _instant = true
            _lv.currentIndex = idx
            _lv.positionViewAtIndex(idx, ListView.Center)
            _instant = false
        }
        if (selectedOption !== option) {
            _syncing = true
            selectedOption = option
            _syncing = false
        }
    }

    property bool _instant: false
    property bool _syncing: false
    property bool _ready: false

    function _mod(i) { return ((i % count) + count) % count }
    function _indexFor(option) {
        var total = count * cycles
        var cur = _lv.currentIndex
        if (!_ready || cur < 0 || cur >= total)
            return Math.floor(cycles / 2) * count + option
        var base = cur - _mod(cur)
        var best = base + option
        if (repeatItems) {
            if (Math.abs(best - count - cur) < Math.abs(best - cur)) best -= count
            if (Math.abs(best + count - cur) < Math.abs(best - cur)) best += count
        }
        return Math.max(0, Math.min(total - 1, best))
    }
    function _fromView() {
        if (!_ready || count < 1 || _lv.currentIndex < 0)
            return
        var o = _mod(_lv.currentIndex)
        if (o !== selectedOption) {
            _syncing = true
            selectedOption = o
            _syncing = false
        }
    }
    onSelectedOptionChanged: if (_ready && !_syncing) scrollToOption(selectedOption, false)
    // the model is (re)built: the middle copy, same option. The model is set
    // here, not bound, so the view resetting its current index to 0 on the
    // new model is not taken for a pick.
    function _reposition() {
        var o = Math.max(0, Math.min(count - 1, selectedOption))
        _ready = false
        _lv.model = Math.max(0, count) * cycles
        if (count < 1)
            return
        _instant = true
        _lv.currentIndex = Math.floor(cycles / 2) * count + o
        _lv.positionViewAtIndex(_lv.currentIndex, ListView.Center)
        _instant = false
        _ready = true
        _fromView()
        if (selectedOption !== o) {
            _syncing = true
            selectedOption = o
            _syncing = false
        }
    }
    property bool _completed: false
    onCountChanged: if (_completed) _reposition()
    onCyclesChanged: if (_completed) _reposition()
    Component.onCompleted: { _completed = true; _reposition() }

    Accessible.role: Accessible.SpinBox
    // R12: the option it shows, as its delegate draws it ("07"); a PickerGroup names the column ("Hour") and this
    // value follows as the description
    readonly property string _shownText: textFor ? String(textFor(selectedOption)) : (selectedOption < 10 ? "0" : "") + selectedOption
    Accessible.name: _shownText
    Accessible.description: _shownText
    /*! The screen reader (stock's Material 3 Picker semantics, wear_m3c_picker_click_to_*_hint): the column
        being set says "Double-tap to Select the value" (a tap goes on), another one "Double-tap to Adjust the
        value" (a tap makes it the one to set); the one being set has the input focus (TalkBack adds "Use
        2-finger swipe, or turn crown or bezel to change" and leaves the crown to it). */
    property string eosA11yClickLabel: focused ? qsTrId("id-ctl-picker-hint-select") : qsTrId("id-ctl-picker-hint-adjust")
    property bool eosA11yInputFocused: focused

    ListView {
        id: _lv
        anchors.fill: parent
        clip: true
        spacing: picker.optionSpacing
        preferredHighlightBegin: height / 2 - picker.optionHeight / 2 + picker.centerOffset
        preferredHighlightEnd: height / 2 + picker.optionHeight / 2 + picker.centerOffset
        highlightRangeMode: ListView.StrictlyEnforceRange
        snapMode: ListView.SnapToItem
        // the crown snaps as stock's Material 3 Picker (HighResSnapRotaryScrollableBehavior,
        // M3S/PickerKt.java:257-322): a speed-dependent share of an option (one per detent turned
        // slowly, up to 1.5 per detent spun fast), at most 2 options an event; RotaryInput (K-08)
        property bool rotarySnapSpeed: true
        highlightMoveDuration: picker._instant ? 0 : Motion.duration(picker.stepDuration)
        highlightMoveVelocity: -1
        boundsBehavior: Flickable.StopAtBounds
        delegate: SpinnerDelegate {
            readonly property int option: picker.count > 0 ? index % picker.count : 0
            readonly property bool invalid: picker.invalidFor ? picker.invalidFor(option) === true : false
            text: picker.textFor ? picker.textFor(option) : zeroPadding(option)
            height: picker.optionHeight
            role: picker.role
            weight: picker.optionWeight
            font.features: picker.fontFeatures
            color: invalid ? picker.invalidColor : isCurr ? picker.contentColor : picker.neighbourColor
            visible: isCurr || picker.showNeighbours
            // Material 2: no edge scaling; the neighbours' own scale below
            edgeScale: picker._flatScaling ? 1 : 0.45
            /*! 0 at the selected place, 1 a pitch or more away (Material 2). */
            readonly property real neighbourFraction: !picker._flatScaling || !_view ? 0
                : Math.min(1, Math.abs(_top + height / 2 - (_view.height / 2 + picker.centerOffset)) / picker.pitch)
            transform: Scale {
                origin.x: width / 2
                origin.y: height / 2
                xScale: picker._flatScaling ? 1 - (1 - picker.neighbourXScale) * neighbourFraction : 1
                yScale: picker._flatScaling ? 1 - (1 - picker.neighbourYScale) * neighbourFraction : 1
            }
            // in the delegate, so the view keeps its drags (the view steals
            // the grab past the drag threshold)
            TapHandler {
                onTapped: picker.tapped()
            }
        }
        onCurrentIndexChanged: {
            if (!picker._instant)
                _gliding.restart()
            picker._fromView()
        }
        onMovementStarted: picker.touched()
    }

    // a crown step or a scrollToOption glide is running
    Timer {
        id: _gliding
        interval: Math.max(1, Motion.duration(picker.stepDuration))
    }


    // the stock fade into the background over the top and bottom 33 %
    Rectangle {
        width: picker.width
        height: picker.height * picker.gradientRatio
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.color.background }
            GradientStop { position: 1; color: "transparent" }
        }
    }
    Rectangle {
        y: picker.height - height
        width: picker.width
        height: picker.height * picker.gradientRatio
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Theme.color.background }
        }
    }
}
