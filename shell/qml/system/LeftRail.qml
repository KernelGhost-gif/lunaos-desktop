// Atmospheric Slim Vertical Left Rail (matches misty-forest editorial shell reference)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Rectangle {
    id: root
    property string activeTitle: "Desktop"
    property bool controlCenterOpen: false

    signal spotlightClicked()
    signal controlCenterClicked()
    signal launcherApp(string appId)
    signal lockClicked()

    width: Theme.railWidth
    color: Theme.railBg

    // Subtle luminous right hairline rim
    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: 1
        color: Theme.borderStrong
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.topMargin: 12
        anchors.bottomMargin: 12
        spacing: 10

        // Top: LunaOS mark (opens Spotlight)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 28; height: 28; radius: 14
            color: markHover.hovered ? Theme.accentSoft : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.motionFast } }
            Image {
                anchors.centerIn: parent
                width: 16; height: 16
                source: "../assets/lunaos-mark.svg"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }
            HoverHandler { id: markHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightClicked() }
        }

        // Workspace selector ring + dots
        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 7

            Repeater {
                model: 4
                delegate: Rectangle {
                    readonly property int ws: index + 1
                    readonly property bool isCurrent: luna.activeWorkspace === ws
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: isCurrent ? 18 : 7
                    height: isCurrent ? 18 : 7
                    radius: width / 2
                    color: isCurrent ? Theme.withAlpha(Theme.accent, 0.28) : Theme.withAlpha(Theme.text, 0.30)
                    border.color: isCurrent ? Theme.accentHero : "transparent"
                    border.width: isCurrent ? 2 : 0
                    Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: luna.activeWorkspace = ws }
                }
            }
        }

        // Subtle divider
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 16; height: 1
            color: Theme.border
        }

        // Quick app icon shortcuts on rail (Search, Files, Privacy, Terminal, Settings)
        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            Repeater {
                model: [
                    { id: "__spot", icon: "search", tip: "Search" },
                    { id: "apps", icon: "spotlight-applications", tip: "App Store" },
                    { id: "files", icon: "folder", tip: "Files" },
                    { id: "privacy", icon: "shield", tip: "Privacy" },
                    { id: "terminal", icon: "terminal", tip: "Terminal" },
                    { id: "settings", icon: "settings", tip: "Settings" }
                ]
                delegate: Rectangle {
                    width: 28; height: 28; radius: 8
                    color: appHov.hovered ? Theme.accentSoft : "transparent"
                    Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                    Image {
                        anchors.centerIn: parent
                        width: 14; height: 14
                        source: "image://lunaos-icons/" + modelData.icon
                        smooth: true
                        opacity: appHov.hovered ? 1.0 : 0.72
                    }
                    HoverHandler { id: appHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            if (modelData.id === "__spot") root.spotlightClicked()
                            else root.launcherApp(modelData.id)
                        }
                    }
                }
            }
        }

        // Flexible middle with subtle rotated active label
        Item {
            Layout.fillHeight: true
            Layout.fillWidth: true
            clip: true

            Text {
                anchors.centerIn: parent
                rotation: -90
                text: (accounts.activeUsername.length > 0 ? accounts.activeUsername : "luna") + "  ·  " + root.activeTitle
                color: Theme.textDim
                font.family: Theme.monoFont
                font.pixelSize: 10
            }
        }

        // Live privacy dot (only shown when real capture is active)
        Column {
            Layout.alignment: Qt.AlignHCenter
            spacing: 5
            visible: broker.micActive || broker.cameraActive || broker.screenActive
            Rectangle { visible: broker.micActive; width: 7; height: 7; radius: 4; color: Theme.warn; TapHandler { onTapped: broker.stopCaptureKind("microphone") } }
            Rectangle { visible: broker.cameraActive; width: 7; height: 7; radius: 4; color: Theme.ok; TapHandler { onTapped: broker.stopCaptureKind("camera") } }
            Rectangle { visible: broker.screenActive; width: 7; height: 7; radius: 4; color: Theme.accent; TapHandler { onTapped: broker.stopCaptureKind("screen") } }
        }

        // Stacked vertical compact date pill
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 30; height: 34; radius: 8
            color: Theme.cardBg
            border.color: Theme.border
            border.width: 1
            Column {
                anchors.centerIn: parent
                spacing: 0
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: luna.shortDayText; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 9 }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: luna.dayNumText; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 10; font.weight: Font.Bold }
            }
        }

        // Stacked vertical clock pill
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 30; height: 34; radius: 8
            color: Theme.withAlpha(Theme.accent, 0.16)
            border.color: Theme.accentBorder
            border.width: 1
            Column {
                anchors.centerIn: parent
                spacing: 0
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: luna.hourText; color: Theme.accentHero; font.family: Theme.monoFont; font.pixelSize: 10; font.weight: Font.Bold }
                Text { anchors.horizontalCenter: parent.horizontalCenter; text: luna.minuteText; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 10; font.weight: Font.DemiBold }
            }
        }

        // Status icons (Network, Control Center)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 28; height: 24; radius: 7
            color: ccHov.hovered || root.controlCenterOpen ? Theme.accentSoft : "transparent"
            Image { anchors.centerIn: parent; width: 13; height: 13; source: "image://lunaos-icons/sliders"; smooth: true; opacity: 0.85 }
            HoverHandler { id: ccHov; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 28; height: 20; radius: 6
            color: "transparent"
            Image {
                anchors.centerIn: parent
                width: 13; height: 13
                source: "image://lunaos-icons/wifi"
                smooth: true
                opacity: sysStats.netStatus === "Offline" ? 0.38 : 0.92
            }
            TapHandler { onTapped: root.controlCenterClicked() }
        }

        // Palette quick-cycle dot (shows current mineral glass tint!)
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 18; height: 18; radius: 9
            color: Theme.accent
            border.color: Theme.accentHero
            border.width: 1.5
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: luna.cyclePalette() }
        }

        // Lock / Account button
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 28; height: 28; radius: 14
            color: lockHov.hovered ? Theme.dangerSoft : Theme.cardBg
            border.color: lockHov.hovered ? Theme.danger : Theme.border
            border.width: 1
            Image { anchors.centerIn: parent; width: 13; height: 13; source: "image://lunaos-icons/lock"; smooth: true; opacity: 0.88 }
            HoverHandler { id: lockHov; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.lockClicked() }
        }
    }
}
