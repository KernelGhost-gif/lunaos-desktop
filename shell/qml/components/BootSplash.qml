// Minimal LunaOS Boot Splash (serene macOS-inspired dark boot screen)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property bool running: true
    property string message: "Starting LunaOS…"
    property real progress: running ? 0.62 : 1.0

    visible: opacity > 0.01
    opacity: running ? 1 : 0
    color: "#000000"

    Behavior on opacity {
        NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.OutCubic }
    }

    Column {
        anchors.centerIn: parent
        spacing: 28

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 82
            height: 82
            source: "../assets/lunaos-mark.svg"
            fillMode: Image.PreserveAspectFit
            smooth: true
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 190
            height: 5
            radius: 3
            color: "#33FFFFFF"
            clip: true

            Rectangle {
                height: parent.height
                width: parent.width * root.progress
                radius: 3
                color: "#F5F7FC"
                Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.message
            font.family: Theme.uiFont
            font.pixelSize: 12
            color: "#8E97AA"
        }
    }
}
