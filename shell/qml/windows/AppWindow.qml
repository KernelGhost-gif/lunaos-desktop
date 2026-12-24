// Rounded Glass Application Window with Multi-layer Elevation & Spring Motion
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property string appId
    property string title
    property string subtitle: ""
    property url iconSource
    property Component contentComponent
    property var desktopController
    property bool active: true
    property bool minimized: false
    property bool maximized: false
    property real restoreX: x
    property real restoreY: y
    property real restoreWidth: width
    property real restoreHeight: height
    property real resizeStartWidth: 0
    property real resizeStartHeight: 0

    signal activated()
    signal closed()

    opacity: 0
    scale: 0.93
    visible: !minimized && opacity > 0.01

    function activateWindow() {
        minimized = false
        opacity = 1
        scale = 1
        activated()
    }
    function minimizeWindow() { minimized = true }
    function toggleMaximize() {
        if (!maximized && parent) {
            restoreX = x; restoreY = y; restoreWidth = width; restoreHeight = height
            x = 8; y = 8; width = parent.width - 16; height = parent.height - 16; maximized = true
        } else {
            x = restoreX; y = restoreY; width = restoreWidth; height = restoreHeight; maximized = false
        }
    }
    function closeWindow() { closeAnimation.start() }
    function focusContent() {
        if (contentLoader.item && contentLoader.item.hasOwnProperty("focusTerminal")) {
            contentLoader.item.focusTerminal()
        }
    }

    Component.onCompleted: openAnimation.start()
    onActiveChanged: {
        if (contentLoader.item && contentLoader.item.hasOwnProperty("windowActive")) {
            contentLoader.item.windowActive = root.active
        }
        if (root.active) Qt.callLater(focusContent)
    }

    // Soft multi-layer ambient elevation shadow
    WindowShadow {
        anchors.fill: parent
        shadowRadius: Theme.windowRadius
        intensity: root.active ? (luna.darkMode ? 1.15 : 0.65) : (luna.darkMode ? 0.55 : 0.30)
        Behavior on intensity { NumberAnimation { duration: Theme.motionNormal } }
    }

    // Main frosted glass window container
    Rectangle {
        anchors.fill: parent
        radius: Theme.windowRadius
        color: Theme.windowBg
        border.color: root.active ? Theme.borderStrong : Theme.border
        border.width: 1
        clip: true

        // Catch empty-area clicks so a covered window cannot receive input.
        MouseArea {
            anchors.fill: parent
            z: 0
            acceptedButtons: Qt.AllButtons
            onPressed: root.activated()
        }

        // Subtle inner top specular reflection
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: 46
            radius: Theme.windowRadius - 1
            gradient: Gradient {
                GradientStop { position: 0.0; color: luna.darkMode ? "#16FFFFFF" : "#30FFFFFF" }
                GradientStop { position: 1.0; color: "#00FFFFFF" }
            }
            z: 2
        }

        // Unified title bar
        Rectangle {
            id: titleBar
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: Theme.titleBarHeight
            color: "transparent"
            z: 3

            TrafficLights {
                anchors.left: parent.left
                anchors.leftMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                active: root.active
                onCloseClicked: root.closeWindow()
                onMinimizeClicked: root.minimizeWindow()
                onZoomClicked: root.toggleMaximize()
            }

            Text {
                anchors.centerIn: parent
                visible: root.appId !== "about"
                text: root.title
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.active ? Theme.text : Theme.textMuted
            }

            Rectangle {
                visible: root.appId !== "about"
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: Theme.border
                opacity: 0.65
            }

            DragHandler {
                target: root
                enabled: !root.maximized
                xAxis.minimum: 0
                xAxis.maximum: root.parent ? Math.max(0, root.parent.width - root.width) : 2000
                yAxis.minimum: 0
                yAxis.maximum: root.parent ? Math.max(0, root.parent.height - 60) : 1200
                onActiveChanged: if (active) root.activated()
            }
            TapHandler {
                acceptedButtons: Qt.LeftButton
                onTapped: root.activated()
                onDoubleTapped: root.toggleMaximize()
            }
        }

        Loader {
            id: contentLoader
            z: 1
            enabled: root.active
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: titleBar.bottom
            anchors.bottom: parent.bottom
            sourceComponent: root.contentComponent
            onLoaded: {
                if (item && item.hasOwnProperty("desktop")) {
                    item.desktop = root.desktopController
                }
                if (item && item.hasOwnProperty("windowActive")) {
                    item.windowActive = root.active
                }
            }
        }
    }

    // Bottom-right resize grip
    Item {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: 18
        height: 18
        visible: !root.maximized

        DragHandler {
            target: null
            cursorShape: Qt.SizeFDiagCursor
            onActiveChanged: {
                if (active) {
                    root.resizeStartWidth = root.width
                    root.resizeStartHeight = root.height
                    root.activated()
                }
            }
            onTranslationChanged: {
                if (active && root.parent) {
                    const maxW = Math.max(360, root.parent.width - root.x)
                    const maxH = Math.max(260, root.parent.height - root.y)
                    root.width = Theme.clamp(root.resizeStartWidth + translation.x, 420, maxW)
                    root.height = Theme.clamp(root.resizeStartHeight + translation.y, 320, maxH)
                }
            }
        }
    }

    ParallelAnimation {
        id: openAnimation
        NumberAnimation { target: root; property: "opacity"; to: 1; duration: Theme.motionNormal; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "scale"; to: 1; duration: Theme.motionSlow; easing.type: Easing.OutBack; easing.overshoot: 1.08 }
    }
    ParallelAnimation {
        id: closeAnimation
        NumberAnimation { target: root; property: "opacity"; to: 0; duration: Theme.motionFast; easing.type: Easing.InCubic }
        NumberAnimation { target: root; property: "scale"; to: 0.94; duration: Theme.motionFast; easing.type: Easing.InCubic }
        onFinished: root.closed()
    }

    Behavior on x { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutQuint } }
    Behavior on y { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutQuint } }
    Behavior on width { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutQuint } }
    Behavior on height { enabled: root.maximized; NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutQuint } }
}
