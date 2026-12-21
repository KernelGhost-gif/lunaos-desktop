// Modern System Settings — Appearance, Drivers & Hardware, App Compatibility
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

RowLayout {
    id: root
    property var desktop
    property string section: "appearance"
    anchors.fill: parent
    anchors.margins: 10
    spacing: 10

    Rectangle {
        Layout.preferredWidth: 192
        Layout.fillHeight: true
        radius: 16
        color: Theme.sidebarBg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 4
            Repeater {
                model: [
                    { id: "appearance", label: "Appearance", icon: "../assets/app-icons/settings.svg" },
                    { id: "hardware", label: "Hardware & Drivers", icon: "../assets/app-icons/photos.svg" },
                    { id: "compat", label: "App Support", icon: "../assets/app-icons/apps.svg" }
                ]
                delegate: Rectangle {
                    Layout.fillWidth: true; height: 36; radius: 10
                    color: root.section === modelData.id ? Theme.accentSoft : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; spacing: 10
                        AppIcon { width: 20; height: 20; source: modelData.icon; fullArtwork: true }
                        Text { text: modelData.label; color: Theme.text; font.pixelSize: 13; font.weight: root.section === modelData.id ? Font.DemiBold : Font.Normal }
                    }
                    TapHandler { onTapped: root.section = modelData.id }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: setCol.implicitHeight + 32
        clip: true

        ColumnLayout {
            id: setCol
            width: parent.width - 28
            x: 14; y: 12
            spacing: 14

            Text {
                text: root.section === "appearance" ? "Appearance"
                     : root.section === "hardware" ? "Hardware & Drivers" : "App Support"
                color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold
            }

            // APPEARANCE
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.section === "appearance"
                spacing: 12

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 74; panelRadius: 14
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        Text { Layout.fillWidth: true; text: "Theme"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Repeater {
                            model: [{ label: "Dark", dark: true }, { label: "Light", dark: false }]
                            delegate: Rectangle {
                                width: 76; height: 30; radius: 15
                                color: luna.darkMode === modelData.dark ? Theme.accent : Theme.controlBg
                                Text { anchors.centerIn: parent; text: modelData.label; color: luna.darkMode === modelData.dark ? "#FFFFFF" : Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                                TapHandler { onTapped: luna.darkMode = modelData.dark }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 70; panelRadius: 14
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 12
                        Text { Layout.fillWidth: true; text: "Accent Color"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Repeater {
                            model: ["#0A84FF", "#32ADE6", "#5E5CE6", "#30D158"]
                            delegate: Rectangle {
                                width: 22; height: 22; radius: 11; color: modelData
                                border.width: luna.accentIndex === index ? 2 : 0; border.color: Theme.text
                                TapHandler { onTapped: luna.accentIndex = index }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 106; panelRadius: 14
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 8
                        Text { text: "Wallpaper"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 3
                            columnSpacing: 8
                            rowSpacing: 8
                            Repeater {
                                model: ["Silk Dark", "Bridge Sunrise", "Bridge Night", "Bridge Dusk", "Bridge Day", "Silk Light"]
                                delegate: Rectangle {
                                    Layout.fillWidth: true; height: 38; radius: 11
                                    color: luna.wallpaperIndex === index ? Theme.accentSoft : Theme.controlBg
                                    border.color: luna.wallpaperIndex === index ? Theme.accent : Theme.border
                                    Text { anchors.centerIn: parent; text: modelData; color: Theme.text; font.pixelSize: 11 }
                                    TapHandler { onTapped: luna.wallpaperIndex = index }
                                }
                            }
                        }
                    }
                }
            }

            // HARDWARE & DRIVERS
            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: drvCol.implicitHeight
                visible: root.section === "hardware"
                panelRadius: 14

                Column {
                    id: drvCol
                    anchors.left: parent.left; anchors.right: parent.right
                    Repeater {
                        model: appCompat.drivers
                        delegate: Item {
                            width: drvCol.width; height: 60
                            Column {
                                anchors.left: parent.left; anchors.leftMargin: 16
                                anchors.right: dPill.left; anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Text { text: modelData.category; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                Text { width: parent.width; elide: Text.ElideRight; text: modelData.devices; color: Theme.textMuted; font.pixelSize: 11 }
                            }
                            StatusPill {
                                id: dPill
                                anchors.right: parent.right; anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.detected ? "Active" : "Supported"
                                tone: modelData.detected ? "ok" : "accent"
                            }
                        }
                    }
                }
            }

            // APP SUPPORT
            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: cmpCol.implicitHeight
                visible: root.section === "compat"
                panelRadius: 14

                Column {
                    id: cmpCol
                    anchors.left: parent.left; anchors.right: parent.right
                    Repeater {
                        model: appCompat.runtimes
                        delegate: Item {
                            width: cmpCol.width; height: 58
                            Column {
                                anchors.left: parent.left; anchors.leftMargin: 16
                                anchors.right: cPill.left; anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter; spacing: 2
                                Text { text: modelData.name; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                Text { width: parent.width; elide: Text.ElideRight; text: modelData.desc; color: Theme.textMuted; font.pixelSize: 11 }
                            }
                            StatusPill {
                                id: cPill
                                anchors.right: parent.right; anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.available ? "Ready" : "Optional"
                                tone: modelData.available ? "ok" : "neutral"
                            }
                        }
                    }
                }
            }
        }
    }
}
