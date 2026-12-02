# Host test of WallClock (src/utils/src/wallclock.{h,cpp}): its ticks on the second, the minute and midnight under
# hand-written POSIX TZ strings (a spring-forward before midnight), enabled, the frequency, timed's settings_changed.
# Qt 6 Core, DBus and Test. Takes about 40 s (it waits for real boundaries). Locally:
#   cmake -S tests/wallclock -B build/wallclock && cmake --build build/wallclock && build/wallclock/tst_wallclock
# tests/run-qemu.sh cross-builds the same (tests/qemu/xbuild-ctests.sh) and runs it under qemu-aarch64.
cmake_minimum_required(VERSION 3.19)
project(tst_wallclock LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Core DBus Test)

set(UTILS ${CMAKE_CURRENT_SOURCE_DIR}/../../src/utils/src)
add_executable(tst_wallclock tst_wallclock.cpp ${UTILS}/wallclock.cpp ${UTILS}/wallclock.h)
target_include_directories(tst_wallclock PRIVATE ${UTILS})
target_link_libraries(tst_wallclock PRIVATE Qt::Core Qt::DBus Qt::Test)

enable_testing()
add_test(NAME tst_wallclock COMMAND tst_wallclock)
