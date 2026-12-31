cmake_minimum_required(VERSION 3.21)
project(catppuccin_plasma_panel LANGUAGES CXX)

find_package(Qt6 REQUIRED COMPONENTS Core DBus Qml)
set(CMAKE_AUTOMOC ON)
add_library(panelstream MODULE stream.cpp launcherresults.h)
target_link_libraries(panelstream PRIVATE Qt6::Core Qt6::DBus Qt6::Qml)
target_compile_definitions(panelstream PRIVATE PANEL_READINGS="${PANEL_READINGS}")
install(TARGETS panelstream LIBRARY DESTINATION share/plasma/plasmoids/org.useeffects.catppuccin.status/contents/ui/stream)
