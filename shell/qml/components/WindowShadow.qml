// Multi-layered soft ambient drop shadow (works identically on hardware & software GL)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick

Item {
    id: root
    property real shadowRadius: 16
    property real intensity: 1.0

    z: -2

    Rectangle {
        anchors.fill: parent
        anchors.margins: -30
        anchors.topMargin: -12
        radius: root.shadowRadius + 30
        color: "#000000"
        opacity: 0.08 * root.intensity
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -20
        anchors.topMargin: -8
        radius: root.shadowRadius + 20
        color: "#000000"
        opacity: 0.11 * root.intensity
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -12
        anchors.topMargin: -4
        radius: root.shadowRadius + 12
        color: "#000000"
        opacity: 0.14 * root.intensity
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: -5
        anchors.topMargin: -1
        radius: root.shadowRadius + 5
        color: "#000000"
        opacity: 0.16 * root.intensity
    }
}
