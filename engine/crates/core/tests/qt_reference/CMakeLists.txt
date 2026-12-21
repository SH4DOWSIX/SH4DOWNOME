# Builds the program that writes bars.tsv from the Qt app's own code. See README.md.
cmake_minimum_required(VERSION 3.16)
project(qt_reference LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
find_package(Qt6 COMPONENTS Core Gui REQUIRED)

set(QT_APP "${CMAKE_CURRENT_SOURCE_DIR}/../../../../../src")

# The built-in subdivisions are private to MetronomeController.cpp, so copy out that one block.
file(READ "${QT_APP}/MetronomeController.cpp" controller)
string(FIND "${controller}" "namespace {" start)
string(FIND "${controller}" "} // namespace" end)
math(EXPR length "${end} - ${start}")
string(SUBSTRING "${controller}" ${start} ${length} pickers)
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/pickers.inc" "${pickers}\n}\n")

add_executable(qt_reference
    main.cpp
    "${QT_APP}/audioengine.cpp" "${QT_APP}/audioengine.h"
    "${QT_APP}/subdivisionpattern.cpp"
)
target_include_directories(qt_reference PRIVATE "${QT_APP}" "${CMAKE_CURRENT_BINARY_DIR}")
target_link_libraries(qt_reference PRIVATE Qt6::Core Qt6::Gui)
