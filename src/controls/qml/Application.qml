/*
 * Copyright (C) 2016 Florent Revest <revestflo@gmail.com>
 *               2015 Tim Süberkrüb <tim.sueberkrueb@web.de>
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
import Nemo.Configuration
import org.asteroid.controls
import org.asteroid.utils

/*!
    \qmltype Application
    \inqmlmodule org.asteroid.controls
    \brief Shows a flat mesh background with indicators.

    The Application type is intended to be used as the top level QML object
    for graphical applications on AsteroidOS.  By default only the top and
    left indicators are visible and the bottom and right indicators are not.

    Here's a short example:

    \qml
    import QtQuick
    import org.asteroid.controls

    Application {
        // Wear OS applications are black (Theme.color.background); this one
        // opts in to the animated flat mesh background instead
        id: myapp
        meshBackground: true
        centerColor: "#00010B"
        outerColor: "#E044A6"
        // make all indicators visible
        rightIndicVisible: true
        bottomIndicVisible: true

        Rectangle {
            id: square
            anchors.centerIn: parent
            color: "yellow"
            width: parent.width * 0.4
            height: parent.height * 0.2
        }
    }
    \endqml
*/

Application_p {
    id: _application
    anchors.fill: parent

    // The layout follows the language (locale-formats-05): rows, anchors, lists
    // and the directional icons mirror in Arabic, Hebrew, Persian ... as stock's
    // supportsRtl layouts do. The swipe back and the swipe to dismiss stay as they
    // are (they work on the touch position, BasicSwipeToDismissBox says "regardless
    // of layout direction"), and so do the keyboard's keys (WearKeyboard).
    LayoutMirroring.enabled: Theme.rtl
    LayoutMirroring.childrenInherit: true

    /*!
        Draw the animated \l FlatMesh gradient behind the content. Off by
        default: every Wear OS application screen is plain black
        (colorScheme.background, AppScaffoldKt.java:28), which also leaves
        the AMOLED pixels off and the GPU idle after touches. Upstream
        applications that want the mesh set this to true.
     */
    property bool meshBackground: false
    /*!
        The background colour: \l Theme color.background (#000000).
     */
    property color backgroundColor: Theme.color.background
    /*!
        Outer color for the flat mesh (only drawn with meshBackground).
     */
    property color outerColor: "#df4829"
    /*!
        Inner color for the flat mesh (only drawn with meshBackground).
     */
    property color centerColor: "#ffaa39"

    /*!
        The Wear Material generation of this application: 3 (default) or 2.
        On Wear OS 6 Clock (Stopwatch, Timer, Alarm), Contacts, Phone and
        Messages are Wear Material 2 apps with fixed colours; an application
        that follows one of them sets \c{materialVersion: 2}. The value is
        written to \l{Theme}{Theme.materialVersion} (each application is its
        own process, so it stays local): the colour roles take the
        Material 2 palette and the Color theme is not applied.
     */
    property int materialVersion: 3
    onMaterialVersionChanged: Theme.materialVersion = materialVersion
    Component.onCompleted: Theme.materialVersion = materialVersion

    function animIndicators() {
        rightIndicator.animate();
        leftIndicator.animate();
        topIndicator.animate();
        bottomIndicator.animate();
    }

    Rectangle {
        id: _background
        anchors.fill: parent
        anchors.bottomMargin: -DeviceSpecs.flatTireHeight
        color: backgroundColor
        visible: !meshBackground
    }

    Loader {
        id: _mesh
        anchors.fill: parent
        anchors.bottomMargin: -DeviceSpecs.flatTireHeight
        active: meshBackground
        sourceComponent: FlatMesh {
            centerColor: _application.centerColor
            outerColor: _application.outerColor
        }
    }

    /*!
        Show the time at the top of the screen, curved along its edge, as
        Wear OS does in its applications (\l TimeText). Defaults to the
        dconf key /org/asteroidos/ux/time-text (false).
    */
    property bool showTime: _timeTextSetting.value

    /*!
        The distance of the time text from the screen edge in px:
        \c{Theme.size.timeTextEdgeMargin} (3.5 dp; 4.5 dp in a Material 2
        application) by default. An application whose stock screen has the
        time higher or lower sets its own (Media Controls: 1 dp, digit top
        y 10, S33).
    */
    property real timeTextMargin: Theme.size.timeTextEdgeMargin

    ConfigurationValue {
        id: _timeTextSetting
        key: "/org/asteroidos/ux/time-text"
        defaultValue: false
    }

    /*!
        The page's scrolling view: the time text scrolls away with it as
        stock does (\l ScrollAway, E46). Unset, the view a finger or the
        crown last scrolled is used (the position indicator reports it).
    */
    property Item scrollFlickable: null
    // set by PositionIndicator when it attaches to a view of this application
    readonly property bool _asteroidAppRoot: true
    property Item _autoScrollFlickable: null

    ScrollAway {
        id: _scrollAway
        flickable: _application.scrollFlickable ? _application.scrollFlickable : _application._autoScrollFlickable
    }

    TimeText {
        id: _timeText
        visible: showTime
        edgeMargin: _application.timeTextMargin
        z: 11
        opacity: _scrollAway.alpha
        transform: [
            Scale {
                origin.x: _timeText.width / 2
                origin.y: 0
                xScale: _scrollAway.scale
                yScale: _scrollAway.scale
            },
            Translate { y: _scrollAway.translateY }
        ]
    }

    /*!
        Is the right indicator visible?
     */
    property alias rightIndicVisible:  rightIndicator.visible
    /*!
        Is the left indicator visible?
     */
    property alias leftIndicVisible:   leftIndicator.visible
    /*!
        Is the top indicator visible?
     */
    property alias topIndicVisible:    topIndicator.visible
    /*!
        Is the bottom indicator visible?
     */
    property alias bottomIndicVisible: bottomIndicator.visible

    Indicator {
        id: rightIndicator
        edge: Qt.RightEdge
        visible: false
        z: 10
        anchors.verticalCenterOffset: DeviceSpecs.flatTireHeight/2
    }

    Indicator {
        id: leftIndicator
        edge: Qt.LeftEdge
        visible: false  // stock app screens draw no edge hints (AppScaffoldKt.java)
        z: 10
        anchors.verticalCenterOffset: DeviceSpecs.flatTireHeight/2
    }

    Indicator {
        id: topIndicator
        edge: Qt.TopEdge
        visible: false  // stock app screens draw no edge hints (AppScaffoldKt.java)
        z: 10
    }

    Indicator {
        id: bottomIndicator
        edge: Qt.BottomEdge
        visible: false
        z: 10
    }

    /* R7 C-19: Developer options > Debug layouts (/org/asteroidos/developer/debug-layout; stock debug.layout,
       ViewGroup.onDebugDraw: the corners of every child's bounds, DEBUG_CORNERS_COLOR rgb(63, 127, 255), 8 dp
       long and 1 dp wide, over everything). Here the corners of every visible item of the application. Nothing
       is made while the switch is off; on, the corners are found again only after a frame (afterAnimating) and
       drawn again only when they moved, so a still screen costs nothing. */
    ConfigurationValue {
        id: _debugLayoutSetting
        key: "/org/asteroidos/developer/debug-layout"
        defaultValue: false
    }
    /*! \internal Debug layouts is drawn (the developer option; a test sets it) */
    property bool _debugLayout: _debugLayoutSetting.value === true || _debugLayoutSetting.value === "true"
    /*! \internal the overlay of Debug layouts, null while it is off */
    readonly property Item _debugLayoutItem: _debugLayoutLoader.item
    Loader {
        id: _debugLayoutLoader
        anchors.fill: parent
        z: 100000
        active: _application._debugLayout
        sourceComponent: Canvas {
            id: _debugCanvas
            enabled: false
            // the rectangles drawn last ([x, y, w, h] in this canvas)
            property var rects: []
            readonly property real lineLength: Theme.dp(8)
            readonly property real lineWidth: Math.max(1, Theme.dp(1))
            function collect() {
                var out = []
                function walk(it, depth) {
                    if (!it || it === _debugCanvas || it.visible !== true || it.opacity <= 0 || depth > 64)
                        return
                    if (it !== _application && it.width >= 1 && it.height >= 1) {
                        var p = it.mapToItem(_debugCanvas, 0, 0)
                        var q = it.mapToItem(_debugCanvas, it.width, it.height)
                        out.push([Math.round(Math.min(p.x, q.x)), Math.round(Math.min(p.y, q.y)),
                                  Math.round(Math.abs(q.x - p.x)), Math.round(Math.abs(q.y - p.y))])
                    }
                    var kids = it.children
                    for (var i = 0; i < kids.length; i++)
                        walk(kids[i], depth + 1)
                }
                walk(_application, 0)
                return out
            }
            function refresh() {
                var r = collect()
                if (JSON.stringify(r) === JSON.stringify(rects))
                    return false
                rects = r
                requestPaint()
                return true
            }
            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = "rgb(63, 127, 255)"
                var L = lineLength, w = lineWidth
                for (var i = 0; i < rects.length; i++) {
                    var x1 = rects[i][0], y1 = rects[i][1], x2 = x1 + rects[i][2], y2 = y1 + rects[i][3]
                    var l = Math.min(L, rects[i][2] / 2, rects[i][3] / 2)
                    // ViewGroup.drawRectCorners: two strokes at each corner, inside the bounds
                    ctx.fillRect(x1, y1, l, w); ctx.fillRect(x1, y1, w, l)
                    ctx.fillRect(x2 - l, y1, l, w); ctx.fillRect(x2 - w, y1, w, l)
                    ctx.fillRect(x1, y2 - w, l, w); ctx.fillRect(x1, y2 - l, w, l)
                    ctx.fillRect(x2 - l, y2 - w, l, w); ctx.fillRect(x2 - w, y2 - l, w, l)
                }
            }
            Connections {
                target: _debugCanvas.Window.window
                function onAfterAnimating() { _debugCanvas.refresh() }
            }
            Component.onCompleted: refresh()
        }
    }

    /* AUDIT-72 C-08: the screen reader (Settings > Accessibility > Screen reader, dconf
       /org/asteroidos/a11y/screen-reader; stock TalkBack). The launcher takes the gestures and speaks;
       the application answers it about its own items (ScreenReaderAgent on the session bus) and draws the
       focus outline over them, as Android's views draw the accessibility focus themselves (the framework's
       accessibility_focus_highlight_color #bf39b500, 4 dp). Nothing is made while it is off. */
    ConfigurationValue {
        id: _screenReaderSetting
        key: "/org/asteroidos/a11y/screen-reader"
        defaultValue: false
    }
    /*! \internal the screen reader is on (a test sets it) */
    property bool _screenReader: _screenReaderSetting.value === true || _screenReaderSetting.value === "true"
    /*! \internal the agent of the screen reader, null while it is off */
    readonly property QtObject _screenReaderAgent: _screenReaderLoader.item ? _screenReaderLoader.item.agent : null
    /*! \internal the agent is not put on the session bus (tests) */
    property bool _screenReaderLocal: false
    Loader {
        id: _screenReaderLoader
        anchors.fill: parent
        z: 100001
        active: _application._screenReader
        sourceComponent: Item {
            id: _reader
            property bool eosA11yHidden: true
            readonly property alias agent: _agent
            ScreenReaderAgent {
                id: _agent
                root: _application
                service: !_application._screenReaderLocal
            }
            Rectangle {
                objectName: "screenReaderFocus"
                visible: _agent.hasFocus && _agent.focusRect.width > 0
                x: _agent.focusRect.x
                y: _agent.focusRect.y
                width: _agent.focusRect.width
                height: _agent.focusRect.height
                color: "transparent"
                radius: Theme.dp(8)
                border.width: Theme.dp(4)
                border.color: "#bf39b500"
            }
        }
    }
}
