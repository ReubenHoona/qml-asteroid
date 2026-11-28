#!/bin/sh
# R7: the English fallback catalog's plural forms (cmake/Asteroid6EnPlurals.cmake, build_translations): a project's
# numerus message gets en_GB's two forms in <project>.en.qm, so "1 second", not "1 seconds". On the build host:
# lupdate, lrelease and lconvert as build_translations runs them (LU = a wrapper "LU <tool> args", default the tools
# on PATH), cmake -P. Usage: tests/cmake/test-en-plurals.sh [WORKDIR]
set -u
D=$(cd "$(dirname "$0")/../.." && pwd)
W=${1:-/tmp/en-plurals-test}
LU=${LU:-}
rm -rf "$W"; mkdir -p "$W/src" "$W/i18n"; cd "$W" || exit 1
PASS=0; FAIL=0
chk() { m=$1; shift; if "$@"; then PASS=$((PASS + 1)); echo "ok   $m"; else FAIL=$((FAIL + 1)); echo "FAIL $m"; fi; }
tool() { if [ -n "$LU" ]; then $LU "$@"; else "$@"; fi; }

cat > src/Page.qml <<'Q'
import QtQuick
Item {
    //% "%n seconds"
    property string a: qsTrId("id-seconds", 3)
    //% "%n step(s) left"
    property string b: qsTrId("id-steps-left", 3)
    //% "%n hours"
    property string c: qsTrId("id-hours-not-in-gb", 3)
    //% "Plain"
    property string d: qsTrId("id-plain")
}
Q
cat > i18n/demo.en_GB.ts <<'Q'
<?xml version="1.0" encoding="utf-8"?>
<!DOCTYPE TS>
<TS version="2.1" language="en_GB">
<context>
    <name></name>
    <message id="id-seconds" numerus="yes">
        <source>%n seconds</source>
        <translation>
            <numerusform>%n second</numerusform>
            <numerusform>%n seconds</numerusform>
        </translation>
    </message>
    <message id="id-steps-left" numerus="yes">
        <source>%n step(s) left</source>
        <translation>
            <numerusform>%n step left &amp; more</numerusform>
            <numerusform>%n steps left; really</numerusform>
        </translation>
    </message>
    <message id="id-plain">
        <source>Plain</source>
        <translation>Plain</translation>
    </message>
</context>
</TS>
Q
# as build_translations: lupdate, the forms, lrelease
tool lupdate -silent -locations none -source-language en -target-language en src/Page.qml -ts demo.en.ts
chk "lupdate leaves the forms empty" grep -q "<numerusform></numerusform>" demo.en.ts
cmake -DTS=demo.en.ts -DGB=i18n/demo.en_GB.ts -P "$D/cmake/Asteroid6EnPlurals.cmake"
chk "the script ran" test $? = 0
tool lrelease -silent -idbased demo.en.ts -qm demo.en.qm 2> /dev/null
tool lconvert -i demo.en.qm -o out.ts
# (a .qm keeps no ids: lconvert writes each id as the source)
chk "id-seconds: one and other from en_GB" sh -c "tr -d '\n' < out.ts | grep -q '<source>id-seconds</source>[ ]*<translation>[ ]*<numerusform>%n second</numerusform>[ ]*<numerusform>%n seconds</numerusform>'"
chk "id-steps-left: entities and semicolons kept" sh -c "tr -d '\n' < out.ts | grep -q '<numerusform>%n step left &amp; more</numerusform>[ ]*<numerusform>%n steps left; really</numerusform>'"
chk "id-hours-not-in-gb: as before (the source for every count)" sh -c "tr -d '\n' < out.ts | grep -q '<source>id-hours-not-in-gb</source>[ ]*<translation>[ ]*<numerusform>%n hours</numerusform>[ ]*<numerusform>%n hours</numerusform>'"
chk "id-plain untouched" sh -c "tr -d '\n' < out.ts | grep -q '<source>id-plain</source>[ ]*<translation>Plain</translation>'"
chk "no unfinished mark on a filled message" sh -c "! tr -d '\n' < demo.en.ts | grep -q 'id=\"id-seconds\" numerus=\"yes\">[^/]*type=\"unfinished\"'"
# no en_GB catalog: nothing changes
cp demo.en.ts before.ts
tool lupdate -silent -locations none -source-language en -target-language en src/Page.qml -ts plain.en.ts
cp plain.en.ts plain0.ts
cmake -DTS=plain.en.ts -DGB=i18n/none.en_GB.ts -P "$D/cmake/Asteroid6EnPlurals.cmake"
chk "no en_GB catalog: the .ts as lupdate wrote it" cmp -s plain.en.ts plain0.ts
echo "PASS $PASS FAIL $FAIL"
[ $FAIL = 0 ]
