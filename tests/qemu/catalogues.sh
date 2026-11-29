#!/bin/sh
# Copyright (C) 2026 eos
# SPDX-License-Identifier: BSD-3-Clause
# Builds the catalogue qml-asteroid of a tree as build_translations does (cmake/Asteroid6Translations.cmake):
# qml-asteroid.<locale>.qm from i18n/*.ts (lrelease), and qml-asteroid.en.qm from the //% texts of
# src/controls/src (lupdate, then lrelease), with the qttools-native of the OE build, without bitbake (its
# lrelease, Qt 6.11, takes ids without -idbased, which it calls deprecated).
# usage: B=<out dir> SYSROOTS=<sysroots-components> [SRCTREE=<tree>] sh tests/qemu/catalogues.sh
set -e
here=$(cd "$(dirname "$0")" && pwd)
C=${SRCTREE:-$(cd "$here/../.." && pwd)}
: "${SYSROOTS:?SYSROOTS= the OE build tmp/sysroots-components}"
: "${B:?B= the out dir}"
H=$SYSROOTS/x86_64
LT=$H/qttools-native/usr/bin
[ -x "$LT/lrelease" ] && [ -x "$LT/lupdate" ] || { echo "catalogues: no lupdate and lrelease in $LT" >&2; exit 2; }
LD_LIBRARY_PATH=
for l in libpcre2-native qtbase-native qtdeclarative-native qttools-native zlib-native zstd-native icu-native \
	glib-2.0-native libffi-native openssl-native qtlanguageserver-native; do
	LD_LIBRARY_PATH=$LD_LIBRARY_PATH${LD_LIBRARY_PATH:+:}$H/$l/usr/lib
done
export LD_LIBRARY_PATH
export LC_ALL=C.UTF-8
mkdir -p "$B"
rm -f "$B"/qml-asteroid.*.qm
"$LT/lupdate" -silent -locations none -source-language en -target-language en \
	"$C"/src/controls/src/*.cpp "$C"/src/controls/src/*.h -ts "$B/qml-asteroid.en.ts"
"$LT/lrelease" -silent "$B/qml-asteroid.en.ts" -qm "$B/qml-asteroid.en.qm"
n=1
for ts in "$C"/i18n/qml-asteroid.*.ts; do
	[ -f "$ts" ] || continue
	"$LT/lrelease" -silent "$ts" -qm "$B/$(basename "$ts" .ts).qm"
	n=$((n + 1))
done
echo "$n catalogues in $B"
