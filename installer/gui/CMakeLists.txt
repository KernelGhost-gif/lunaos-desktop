# SPDX-License-Identifier: GPL-3.0-only
cmake_minimum_required(VERSION 3.22)
project(LunaOSInstaller VERSION 0.1.0 LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
find_package(Qt6 REQUIRED COMPONENTS Core Gui Qml Quick QuickControls2)
qt_standard_project_setup()
qt_add_executable(lunaos-installer main.cpp)
qt_add_qml_module(lunaos-installer
    URI LunaOSInstaller
    VERSION 1.0
    QML_FILES Main.qml
    RESOURCES assets/lunaos-mark.svg
)
target_link_libraries(lunaos-installer PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::QuickControls2
)
target_compile_options(lunaos-installer PRIVATE -Wall -Wextra -Wpedantic)
install(TARGETS lunaos-installer RUNTIME DESTINATION bin)
