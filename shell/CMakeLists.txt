# LunaOS Wayland Desktop Shell (Qt 6 / QML)
# SPDX-License-Identifier: GPL-3.0-only

cmake_minimum_required(VERSION 3.22)
project(LunaOS VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 WaylandCompositor)
find_package(OpenSSL REQUIRED COMPONENTS Crypto)
find_library(PAM_LIBRARY pam REQUIRED)
if(UNIX AND NOT APPLE)
    find_library(LIBUTIL util REQUIRED)
endif()
qt_standard_project_setup()

qt_add_executable(lunaos-desktop)

set_source_files_properties(qml/theme/Theme.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

file(GLOB LUNAOS_ICON_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" CONFIGURE_DEPENDS "qml/assets/icons/*.svg")
file(GLOB LUNAOS_APP_ICON_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" CONFIGURE_DEPENDS "qml/assets/app-icons/*.svg")
file(GLOB LUNAOS_WALLPAPER_FILES RELATIVE "${CMAKE_CURRENT_SOURCE_DIR}" CONFIGURE_DEPENDS "qml/assets/wallpapers/*.svg" "qml/assets/wallpapers/*.jpg")

qt_add_qml_module(lunaos-desktop
    URI LunaOS
    VERSION 1.0
    RESOURCE_PREFIX /qt/qml
    QML_FILES
        qml/Compositor.qml
        qml/theme/Theme.qml
        qml/components/AppIcon.qml
        qml/components/GlassPanel.qml
        qml/components/WindowShadow.qml
        qml/components/TrafficLights.qml
        qml/components/StatusPill.qml
        qml/components/BootSplash.qml
        qml/components/WindowChrome.qml
        qml/desktop/DesktopSurface.qml
        qml/desktop/DesktopWidgets.qml
        qml/desktop/Wallpaper.qml
        qml/dock/Dock.qml
        qml/windows/AppWindow.qml
        qml/system/MenuBar.qml
        qml/system/LeftRail.qml
        qml/system/LockScreen.qml
        qml/system/ControlCenter.qml
        qml/system/Spotlight.qml
        qml/system/PermissionDialog.qml
        qml/pages/PrivacyCenterPage.qml
        qml/pages/FilesPage.qml
        qml/pages/AppsPage.qml
        qml/pages/NotesPage.qml
        qml/pages/PhotosPage.qml
        qml/pages/MusicPage.qml
        qml/pages/TerminalPage.qml
        qml/pages/SettingsPage.qml
        qml/pages/AboutPage.qml
    RESOURCES
        qml/assets/lunaos-mark.svg
        ${LUNAOS_WALLPAPER_FILES}
        ${LUNAOS_APP_ICON_FILES}
        ${LUNAOS_ICON_FILES}
    SOURCES
        src/main.cpp
        src/common/LunaState.h
        src/common/LunaState.cpp
        src/common/AccountService.h
        src/common/AccountService.cpp
        src/common/SystemStatsService.h
        src/common/SystemStatsService.cpp
        src/common/TasksService.h
        src/common/TasksService.cpp
        src/common/ClipboardService.h
        src/common/ClipboardService.cpp
        src/common/PermissionBrokerModel.h
        src/common/PermissionBrokerModel.cpp
        src/common/FilesService.h
        src/common/FilesService.cpp
        src/common/TerminalService.h
        src/common/TerminalService.cpp
        src/common/AppCompatService.h
        src/common/AppCompatService.cpp
        src/common/DesktopEntryParser.h
        src/common/AppStoreService.h
        src/common/AppStoreService.cpp
        src/common/WindowModel.h
        src/common/WindowModel.cpp
        src/common/IconProvider.h
        src/common/IconProvider.cpp
)

target_compile_options(lunaos-desktop PRIVATE -Wall -Wextra -Wpedantic)

target_link_libraries(lunaos-desktop PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::Network
    Qt6::Qml
    Qt6::Quick
    Qt6::QuickControls2
    Qt6::WaylandCompositor
    OpenSSL::Crypto
    ${PAM_LIBRARY}
)
if(UNIX AND NOT APPLE)
    target_link_libraries(lunaos-desktop PRIVATE ${LIBUTIL})

    # The smoke executable exercises the same PTY service used by TerminalPage.
    qt_add_executable(terminal-service-smoke
        tests/terminal_service_smoke.cpp
        src/common/TerminalService.h
        src/common/TerminalService.cpp
    )
    target_include_directories(terminal-service-smoke PRIVATE src)
    target_link_libraries(terminal-service-smoke PRIVATE Qt6::Core ${LIBUTIL})
    target_compile_options(terminal-service-smoke PRIVATE -Wall -Wextra -Wpedantic)
endif()

install(TARGETS lunaos-desktop RUNTIME DESTINATION opt/lunaos/bin)
install(PROGRAMS packaging/scripts/lunaos-session DESTINATION opt/lunaos/bin)
install(PROGRAMS packaging/scripts/lunaos-sway-session DESTINATION opt/lunaos/bin)
install(PROGRAMS packaging/sway/lunaos-sway-status DESTINATION opt/lunaos/bin)
install(FILES packaging/sway/config packaging/sway/foot.ini DESTINATION opt/lunaos/sway)
install(FILES packaging/sway/lunaos-sway.desktop DESTINATION usr/share/wayland-sessions)
install(FILES packaging/systemd/lunaos-shell.service DESTINATION lib/systemd/system)
