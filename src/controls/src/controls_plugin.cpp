/*
 * Copyright (C) 2015 - Florent Revest <revestflo@gmail.com>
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

#include "controls_plugin.h"
#include "rotaryinput.h"
#include "framediagnostics.h"
#include "controltexts.h"
#include <QFont>
#include <QGuiApplication>

void ControlsPlugin::initializeEngine(QQmlEngine *engine, const char *uri)
{
    Q_UNUSED(engine)
    Q_UNUSED(uri)
    QGuiApplication::setFont(QFont("Noto Sans"));
    /* The crown scrolls lists and pickers in every application */
    RotaryInput::install();
    /* QT_LOGGING_RULES=asteroid.frames.debug=true: why each frame is drawn */
    FrameDiagnostics::install();
    /* The controls' own texts (the pickers', the dialogs', ...) in the program's language: the catalogue
       qml-asteroid, which follows the program's language changes (R11 K-05) */
    ControlTexts::install();
}
