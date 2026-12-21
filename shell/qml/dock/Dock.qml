// Clean Frosted Glass Dock (matches reference screenshots)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property var activeApps: []
    property int hoveredIndex: -1
    signal launchApp(string appId)
    signal spotlightRequested()
    signal promptRequested()

    readonly property var apps: [
        { id: "files", title: "Files", icon: "../assets/app-icons/files.svg" },
        { id: "apps", title: "Apps", icon: "../assets/app-icons/apps.svg" },
        { id: "privacy", title: "Privacy", icon: "../assets/app-icons/privacy.svg" },
        { id: "notes", title: "Notes", icon: "../assets/app-icons/notes.svg" },
        { id: "photos", title: "Photos", icon: "../assets/app-icons/photos.svg" },
        { id: "music", title: "Music", icon: "../assets/app-icons/music.svg" },
        { id: "terminal", title: "Terminal", icon: "../assets/app-icons/terminal.svg" },
        { id: "settings", title: "Settings", icon: "../assets/app-icons/settings.svg" },
        { id: "about", title: "About", icon: "../assets/app-icons/about.svg" }
    ]

    width: dockRow.implicitWidth + 26
    height: 66

    // Uniform frosted glass pill (no harsh horizontal split line)
    Rectangle {
        anchors.fill: parent
        radius: 22
        color: luna.darkMode ? "#78141720" : "#52FFFFFF"
        border.color: luna.darkMode ? "#32FFFFFF" : "#6BFFFFFF"
        border.width: 1
    }

    Row {
        id: dockRow
        anchors.centerIn: parent
        spacing: 8

        Repeater {
            model: root.apps
            delegate: Item {
                id: slot
                readonly property bool isOpen: root.activeApps.indexOf(modelData.id) >= 0
                readonly property int distance: root.hoveredIndex < 0 ? 99 : Math.abs(root.hoveredIndex - index)
                readonly property real iconSize: distance === 0 ? 60 : (distance === 1 ? 54 : 48)

                width: Math.max(48, iconSize)
                height: 58

                AppIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: slot.distance === 0 ? 11 : (slot.distance === 1 ? 7 : 5)
                    width: slot.iconSize
                    height: slot.iconSize
                    source: modelData.icon
                    fullArtwork: true
                    scale: itemTap.pressed ? 0.86 : 1.0
                    Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
                    Behavior on anchors.bottomMargin { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }
                    Behavior on scale { NumberAnimation { duration: 100 } }
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: slot.isOpen ? 4 : 0
                    height: 4
                    radius: 2
                    color: "#FFFFFF"
                    opacity: slot.isOpen ? 0.92 : 0
                }

                HoverHandler {
                    cursorShape: Qt.PointingHandCursor
                    onHoveredChanged: {
                        if (hovered) root.hoveredIndex = index
                        else if (root.hoveredIndex === index) root.hoveredIndex = -1
                    }
                }
                TapHandler {
                    id: itemTap
                    onTapped: root.launchApp(modelData.id)
                }
                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
            }
        }

        Rectangle {
            width: 1
            height: 36
            anchors.verticalCenter: parent.verticalCenter
            color: luna.darkMode ? "#36FFFFFF" : "#55FFFFFF"
        }

        Item {
            width: 48; height: 58
            AppIcon { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; width: 48; height: 48; source: "../assets/app-icons/search.svg"; fullArtwork: true }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.spotlightRequested() }
        }

        Item {
            width: 48; height: 58
            AppIcon { anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 5; width: 48; height: 48; source: "../assets/app-icons/lock.svg"; fullArtwork: true }
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.promptRequested() }
        }
    }
}
