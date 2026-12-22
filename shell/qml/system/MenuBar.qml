// Clear Borderless Menu Bar (matches latest macOS reference screenshots)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property string activeTitle: "Desktop"
    property bool controlCenterOpen: false

    signal spotlightClicked()
    signal controlCenterClicked()
    signal aboutClicked()
    signal menuLaunch(string appId)

    height: 28

    // Feather-light readability scrim over bright skies (no solid bar)
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 44
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#36000000" }
            GradientStop { position: 1.0; color: "#00000000" }
        }
    }

    // Left: Crescent mark + active app name + clean menus
    Row {
        anchors.left: parent.left
        anchors.leftMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Rectangle {
            width: 28
            height: 22
            radius: 5
            color: markHover.hovered ? "#28FFFFFF" : "transparent"

            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: "../assets/lunaos-mark.svg"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            HoverHandler { id: markHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.aboutClicked() }
        }

        Item {
            width: activeLbl.implicitWidth + 14
            height: 22
            Text {
                id: activeLbl
                anchors.centerIn: parent
                text: root.activeTitle
                font.family: Theme.uiFont
                font.pixelSize: 13
                font.weight: Font.Bold
                color: "#FFFFFF"
            }
        }

        Repeater {
            model: [
                { label: "File", app: "files" },
                { label: "Edit", app: "" },
                { label: "View", app: "" },
                { label: "Go", app: "apps" },
                { label: "Window", app: "" },
                { label: "Help", app: "about" }
            ]
            delegate: Rectangle {
                width: itemTxt.implicitWidth + 14
                height: 22
                radius: 5
                color: itemHover.hovered ? "#28FFFFFF" : "transparent"
                Text {
                    id: itemTxt
                    anchors.centerIn: parent
                    text: modelData.label
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    color: "#FFFFFF"
                }
                HoverHandler { id: itemHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { if (modelData.app.length > 0) root.menuLaunch(modelData.app) } }
            }
        }
    }

    // Right: Crisp borderless status icons directly on the wallpaper
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12

        // Live privacy dots (only shown when active)
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            visible: broker.micActive || broker.cameraActive || broker.screenActive
            Rectangle { visible: broker.micActive; width: 6; height: 6; radius: 3; color: "#FF9F0A"; TapHandler { onTapped: broker.stopCaptureKind("microphone") } }
            Rectangle { visible: broker.cameraActive; width: 6; height: 6; radius: 3; color: "#30D158"; TapHandler { onTapped: broker.stopCaptureKind("camera") } }
            Rectangle { visible: broker.screenActive; width: 6; height: 6; radius: 3; color: "#38BDF8"; TapHandler { onTapped: broker.stopCaptureKind("screen") } }
        }

        // Real battery indicator (shown only when a battery exists under /sys/class/power_supply)
        Rectangle {
            visible: sysStats.hasBattery
            anchors.verticalCenter: parent.verticalCenter
            width: 22; height: 11; radius: 3
            color: "transparent"
            border.color: "#DDFFFFFF"
            border.width: 1
            Rectangle {
                anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom; anchors.margins: 2
                width: Math.max(0, Math.round(18 * (Math.max(0, sysStats.batteryPercent) / 100.0)))
                radius: 1
                color: sysStats.batteryPercent >= 0 && sysStats.batteryPercent <= 15 ? "#FF453A" : "#FFFFFF"
            }
        }

        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: 14; height: 14
            source: "image://lunaos-icons/wifi"
            smooth: true
            opacity: sysStats.netStatus === "Offline" ? 0.38 : 0.95
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        Image {
            anchors.verticalCenter: parent.verticalCenter
            width: 13; height: 13
            source: "image://lunaos-icons/search"
            smooth: true
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightClicked() }
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 24; height: 20; radius: 6
            color: (root.controlCenterOpen || ccHover.hovered) ? "#2EFFFFFF" : "transparent"
            Image {
                anchors.centerIn: parent
                width: 14; height: 14
                source: "image://lunaos-icons/sliders"
                smooth: true
            }
            HoverHandler { id: ccHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7
            Text { text: luna.dateText; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium; color: "#FFFFFF" }
            Text { text: luna.clockText; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Medium; color: "#FFFFFF" }
        }
    }
}
