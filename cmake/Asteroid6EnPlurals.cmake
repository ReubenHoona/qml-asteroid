# Copyright (C) 2026 eos
# SPDX-License-Identifier: BSD-3-Clause
#
# The English fallback catalog's plural forms (build_translations, Asteroid6Translations.cmake).
# lupdate writes the English .ts of a project's sources with empty forms for every numerus message, so lrelease
# gave the //% text ("%n seconds") for every count, also 1 ("1 seconds"). This fills the two English forms (one,
# other) of each numerus message from the project's en_GB catalog, whose forms are stock's English, and marks the
# message finished; messages en_GB has no forms for are left as they were.
#
#   cmake -DTS=<the generated .en.ts> -DGB=<the project's .en_GB.ts> -P Asteroid6EnPlurals.cmake

if(NOT TS OR NOT EXISTS "${TS}")
	message(FATAL_ERROR "Asteroid6EnPlurals: no TS")
endif()
if(NOT GB OR NOT EXISTS "${GB}")
	return()
endif()

# the numerus messages of a catalog: for each one, its id and its whole <message> text
function(_eos_numerus_messages text out_ids)
	set(ids "")
	set(rest "${text}")
	while(TRUE)
		string(FIND "${rest}" "numerus=\"yes\"" at)
		if(at EQUAL -1)
			break()
		endif()
		# back to the start of its <message
		string(SUBSTRING "${rest}" 0 ${at} head)
		string(FIND "${head}" "<message" start REVERSE)
		string(SUBSTRING "${rest}" ${start} -1 from)
		string(FIND "${from}" "</message>" end)
		if(end EQUAL -1)
			break()
		endif()
		math(EXPR len "${end} + 10")
		string(SUBSTRING "${from}" 0 ${len} msg)
		if(msg MATCHES "<message id=\"([^\"]+)\"")
			set(id "${CMAKE_MATCH_1}")
			list(APPEND ids "${id}")
			set(_eos_msg_${id} "${msg}" PARENT_SCOPE)
		endif()
		math(EXPR next "${start} + ${len}")
		string(SUBSTRING "${rest}" ${next} -1 rest)
	endwhile()
	set(${out_ids} "${ids}" PARENT_SCOPE)
endfunction()

file(READ "${GB}" gb)
file(READ "${TS}" ts)
_eos_numerus_messages("${gb}" gb_ids)
foreach(id IN LISTS gb_ids)
	set(gbmsg "${_eos_msg_${id}}")
	# the forms en_GB has, finished ones only
	if(gbmsg MATCHES "type=\"(unfinished|vanished|obsolete)\"")
		continue()
	endif()
	if(NOT gbmsg MATCHES "<translation>[ \t\r\n]*(<numerusform>[^<]*</numerusform>[ \t\r\n]*<numerusform>[^<]*</numerusform>)[ \t\r\n]*</translation>")
		continue()
	endif()
	set(forms "${CMAKE_MATCH_1}")
	if(forms MATCHES "<numerusform></numerusform>")
		continue()
	endif()
	# the same message in the English .ts: its translation element replaced
	string(FIND "${ts}" "<message id=\"${id}\" numerus=\"yes\">" at)
	if(at EQUAL -1)
		continue()
	endif()
	string(SUBSTRING "${ts}" 0 ${at} before)
	string(SUBSTRING "${ts}" ${at} -1 from)
	string(FIND "${from}" "</message>" end)
	string(SUBSTRING "${from}" 0 ${end} msg)
	string(SUBSTRING "${from}" ${end} -1 after)
	string(REGEX REPLACE "<translation[^>]*>.*</translation>" "<translation>${forms}</translation>" msg "${msg}")
	set(ts "${before}${msg}${after}")
endforeach()
file(WRITE "${TS}" "${ts}")
