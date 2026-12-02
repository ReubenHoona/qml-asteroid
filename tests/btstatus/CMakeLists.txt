# Host test of BluetoothStatus (src/utils/src/bluetoothstatus.{h,cpp}): powered, connected and the turning states from
# BlueZ's Adapter1.PowerState, fed as QtDBus hands them over (no bus is used). Qt 6 Core, DBus and Test. Locally:
#   cmake -S tests/btstatus -B build/btstatus && cmake --build build/btstatus && build/btstatus/tst_btstatus
# tests/run-qemu.sh cross-builds the same (tests/qemu/xbuild-ctests.sh) and runs it under qemu-aarch64.
cmake_minimum_required(VERSION 3.19)
project(tst_btstatus LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 REQUIRED COMPONENTS Core DBus Test)

set(UTILS ${CMAKE_CURRENT_SOURCE_DIR}/../../src/utils/src)
add_executable(tst_btstatus tst_btstatus.cpp ${UTILS}/bluetoothstatus.cpp ${UTILS}/bluetoothstatus.h)
target_include_directories(tst_btstatus PRIVATE ${UTILS})
target_link_libraries(tst_btstatus PRIVATE Qt::Core Qt::DBus Qt::Test)

enable_testing()
add_test(NAME tst_btstatus COMMAND tst_btstatus)
