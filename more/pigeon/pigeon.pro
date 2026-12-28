QT += core gui network qml quick quickcontrols2 dbus webenginequick

CONFIG += c++17 release
TARGET = pigeon-app
TEMPLATE = app

HEADERS += src/core.h src/gate.h src/theme.h src/translator.h
SOURCES += src/main.cpp src/core.cpp src/theme.cpp src/translator.cpp
RESOURCES += src/resources.qrc
