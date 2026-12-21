// App Icon — supports bespoke 128x128 layered SVGs or fallback squircle
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick

Item {
    id: root
    property url source
    property bool fullArtwork: false
    property color backgroundColor: "#0A84FF"
    property color secondaryColor: Qt.darker(backgroundColor, 1.32)
    property real iconScale: 0.56
    property real cornerRatio: 0.24

    // Full bespoke SVG icon (files.svg, privacy.svg, etc.)
    Image {
        anchors.fill: parent
        visible: root.fullArtwork
        source: root.source
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
    }

    // Fallback tinted squircle + glyph icon
    Rectangle {
        anchors.fill: parent
        visible: !root.fullArtwork
        radius: Math.round(width * root.cornerRatio)
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.lighter(root.backgroundColor, 1.18) }
            GradientStop { position: 0.55; color: root.backgroundColor }
            GradientStop { position: 1.0; color: root.secondaryColor }
        }
        border.color: "#38FFFFFF"
        border.width: 1

        Image {
            anchors.centerIn: parent
            width: Math.round(parent.width * root.iconScale)
            height: width
            source: root.source
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
        }
    }
}
