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
    property real dragStartX: 0
    property real dragStartY: 0
    property real resizeStartWidth: 0
    property real resizeStartHeight: 0

    x: maximized ? 0 : posX
    y: maximized ? 0 : posY
    width: maximized && parent ? parent.width : windowWidth
    height: maximized && parent ? parent.height : windowHeight
    visible: !minimized
    z: root.active ? 10000 : root.windowIndex

    WindowShadow {
        anchors.fill: parent
        shadowRadius: Theme.windowRadius
        intensity: root.active ? 0.95 : 0.48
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
                onActiveChanged: {
                    if (active) {
                        root.dragStartX = root.posX
                        root.dragStartY = root.posY
                        windows.focusWindow(root.windowIndex)
                    }
                }
                onTranslationChanged: {
                    if (active) {
                        const maxX = root.parent ? Math.max(0, root.parent.width - root.width) : 2048
                        const maxY = root.parent ? Math.max(0, root.parent.height - 48) : 1200
                        windows.moveWindow(root.windowIndex,
                                           Math.round(Math.max(0, Math.min(maxX, root.dragStartX + translation.x))),
                                           Math.round(Math.max(0, Math.min(maxY, root.dragStartY + translation.y))))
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

            TapHandler {
                acceptedButtons: Qt.LeftButton
                gesturePolicy: TapHandler.DragThreshold
                onTapped: windows.focusWindow(root.windowIndex)
            }
        }
    }

    Item {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 20
        height: 20
        visible: !root.maximized
        z: 5

        HoverHandler { cursorShape: Qt.SizeFDiagCursor }
        DragHandler {
            target: null
            onActiveChanged: {
                if (active) {
                    root.resizeStartWidth = root.windowWidth
                    root.resizeStartHeight = root.windowHeight
                    windows.focusWindow(root.windowIndex)
                }
            }
            onTranslationChanged: {
                if (active && root.parent) {
                    const maxWidth = Math.max(360, root.parent.width - root.x)
                    const maxHeight = Math.max(260, root.parent.height - root.y)
                    windows.resizeWindow(root.windowIndex,
                        Math.round(Math.max(360, Math.min(maxWidth, root.resizeStartWidth + translation.x))),
                        Math.round(Math.max(260, Math.min(maxHeight, root.resizeStartHeight + translation.y))))
                }
            }
        }
    }
    }
}
