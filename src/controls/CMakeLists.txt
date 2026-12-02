set(SRC
	src/controls_plugin.cpp
	src/application_p.cpp
	src/gesturesextension.cpp
	src/flatmesh.cpp
	src/flatmeshnode.cpp
	src/icon.cpp
	src/haptics.cpp
	src/rotaryinput.cpp
	src/crownspeed.cpp
	src/edgeeffect.cpp
	src/edgelayout.cpp
	src/framediagnostics.cpp
	src/backswipearea.cpp
	src/wordpredictor.cpp
	src/keyboardnames.cpp
	src/controltexts.cpp
	src/debuglayout.cpp
	src/spring.cpp
	src/scrollphysics.cpp
	src/palette.cpp
	src/screenreaderagent.cpp
)
set(HEADERS
	src/controls_plugin.h
	src/application_p.h
	src/gesturesextension.h
	src/flatmesh.h
	src/flatmeshnode.h
	src/flatmeshgeometry.h
	src/icon.h
	src/haptics.h
	src/rotaryinput.h
	src/crownspeed.h
	src/edgeeffect.h
	src/edgelayout.h
	src/framediagnostics.h
	src/backswipearea.h
	src/wordpredictor.h
	src/keyboardnames.h
	src/controltexts.h
	src/debuglayout.h
	src/spring.h
	src/scrollphysics.h
	src/palette.h
	src/palette_core.h
	src/screenreaderagent.h
)

set(controls
        Application
        ArcPageIndicator
        BorderGestureArea
        CircularSpinner
        Confirmation
        Dims
        HandWritingKeyboard
        HighlightBar
        IconButton
        Indicator
        IntSelector
        Label
        LabeledActionButton
        LabeledSwitch
        LayerStack
        ListItem
        ListRow
        Marquee
        OptionCycler
        PageDot
        PageHeader
        Particle
        PositionIndicator
        RemorseTimer
        RowSeparator
        SegmentedArc
        Spinner
        SpinnerDelegate
        StatusPage
        Switch
        TextArea
        TextBase
        TextField
        Theme
        TimeText
        TimeFormat
        UnitSystem
        ValueMeter
        WearKeyboard
        KeyboardLanguages
        Motion
        ScalingList
        Ripple
        Button
        FilledTonalButton
        OutlinedButton
        CompactButton
        TextButton
        SwitchButton
        RadioButton
        CheckboxButton
        ListHeader
        ListSubHeader
        Card
        AppCard
        TitleCard
        EdgeButton
        ProgressArc
        CircularProgressIndicator
        ArcProgressIndicator
        LinearProgressIndicator
        ProgressDialog
        Placeholder
        Stepper
        InlineSlider
        SwipeToReveal
        ScrollAway
        LoadingRow
        Dialog
        AlertDialog
        Toast
        DialogGlyph
        CurvedText
        Picker
        PickerGroup
        TimePicker
        DatePicker
        NumberPicker
        VoiceInput
        EmojiPage
        GlideTrail
)

foreach(control ${controls})
    list(APPEND controls-qml "qml/${control}.qml")
endforeach()
# WearKeyboard: its geometry and key sets are a .pragma library script; the keyboards of the languages
# (generated: keyboard/gen-languages.py) and Korean's jamo composition too
list(APPEND controls-qml "qml/keyboard/KeyboardLayout.js" "qml/keyboard/LanguageKeyboards.js" "qml/keyboard/Hangul.js")
# EmojiPage: the generated emoji data (emoji/gen-emoji.py) and its logic are .pragma library scripts
list(APPEND controls-qml "qml/emoji/EmojiData.js" "qml/emoji/EmojiLogic.js")
# WearKeyboard: prediction (next words, autocorrect, double space) and the glide decoder are .pragma library scripts
list(APPEND controls-qml "qml/keyboard/prediction/NextWordData.js" "qml/keyboard/prediction/PredictionLogic.js"
                         "qml/keyboard/prediction/GlideDecoder.js")

set_source_files_properties(qml/Dims.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(qml/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(qml/Motion.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(qml/TimeFormat.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(qml/UnitSystem.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
set_source_files_properties(qml/KeyboardLanguages.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

qt6_add_qml_module(asteroidcontrolsplugin
    URI org.asteroid.controls
    VERSION 1.0
    PLUGIN_TARGET asteroidcontrolsplugin
    CLASS_NAME ControlsPlugin
    NO_GENERATE_PLUGIN_SOURCE
    SOURCES ${SRC} ${HEADERS}
    QML_FILES ${controls-qml}
)

target_include_directories(asteroidcontrolsplugin PRIVATE src)

# FlatMesh reads its idle timeout from dconf (MDConfItem)
find_package(PkgConfig REQUIRED)
pkg_check_modules(MLITE6 REQUIRED IMPORTED_TARGET mlite6)
# KeyboardNames: the keyboard languages' names in the system language (ICU's display names)
pkg_check_modules(ICU REQUIRED IMPORTED_TARGET icu-i18n icu-uc)


set(controls-docs "$<LIST:TRANSFORM,$<LIST:TRANSFORM,$<LOWER_CASE:${controls}>,PREPEND,qml->,APPEND,.html>")
set(doc-dir "${CMAKE_BINARY_DIR}/doc/html")
set(full-controls-docs "$<LIST:TRANSFORM,${controls-docs},PREPEND,${doc-dir}>")

add_custom_target(
    doc
    DEPENDS "${full-controls-docs}"
)

add_custom_command(
    OUTPUT  "${full-controls-docs}"
    COMMAND "qdoc" "-indexdir" "/usr/share/doc/qt5" "-outputdir" "${doc-dir}" "${CMAKE_CURRENT_SOURCE_DIR}/master.qdocconf" "-single-exec"
    COMMENT "Generating HTML format Reference documentation..." VERBATIM
)

qt6_generate_wayland_protocol_client_sources(asteroidcontrolsplugin
    FILES "${CMAKE_SOURCE_DIR}/wayland-protocols/asteroid-gestures-unstable-v1.xml"
)

target_link_libraries(
    asteroidcontrolsplugin
    PRIVATE
        Qt::DBus
        Qt::Qml
        Qt::Quick
        Qt::QuickPrivate
        Qt::QmlPrivate
        Qt::Svg
        Qt::WaylandClient
        Qt::GuiPrivate
        PkgConfig::MLITE6
        PkgConfig::ICU
)

install(
    TARGETS asteroidcontrolsplugin
    DESTINATION ${KDE_INSTALL_QMLDIR}/org/asteroid/controls
)
install(
    FILES "${CMAKE_CURRENT_BINARY_DIR}/qmldir"
    DESTINATION ${KDE_INSTALL_QMLDIR}/org/asteroid/controls
)
