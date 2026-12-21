// Wayland client surface frame with left-aligned traffic lights
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtWayland.Compositor
import LunaOS

Item {
    id: root
    property int windowIndex: -1
    property var shellSurface
    property string title: "Sandboxed App"
    property string appId: ""
    property real posX: 120
    property real posY: 96
    property real windowWidth: 820
    property real windowHeight: 540
    property bool active: true
    property bool minimized: false
    property bool maximized: false

    x: maximized ? 0 : posX
    y: maximized ? 0 : posY
    width: maximized && parent ? parent.width : windowWidth
    height: maximized && parent ? parent.height : windowHeight
    visible: !minimized

    Rectangle {
        anchors.fill: parent
        anchors.margins: -12
        radius: Theme.windowRadius + 12
        color: Theme.shadow
        opacity: root.active ? 0.55 : 0.25
        z: -1
    }

    Rectangle {
        anchors.fill: parent
        radius: root.maximized ? 0 : Theme.windowRadius
        color: Theme.windowBg
        border.color: root.active ? Theme.borderStrong : Theme.border
        border.width: 1
        clip: true

        Rectangle {
            id: chromeBar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Theme.titleBarHeight
            color: "transparent"

            TrafficLights {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                active: root.active
                onCloseClicked: windows.removeWindow(root.windowIndex)
                onMinimizeClicked: windows.setMinimized(root.windowIndex, true)
                onZoomClicked: windows.toggleMaximize(root.windowIndex)
            }

            Text {
                anchors.centerIn: parent
                text: root.title
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.active ? Theme.text : Theme.textMuted
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.border
            }

            DragHandler {
                enabled: !root.maximized
                target: null
                onActiveChanged: if (active) windows.focusWindow(root.windowIndex)
                onTranslationChanged: {
                    if (active) {
                        windows.moveWindow(root.windowIndex, root.posX + translation.x, root.posY + translation.y)
                    }
                }
            }
        }

        ShellSurfaceItem {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: chromeBar.bottom
            anchors.bottom: parent.bottom
            shellSurface: root.shellSurface
            focusOnClick: true
            onSurfaceDestroyed: windows.removeWindow(root.windowIndex)
        }
    }
}
