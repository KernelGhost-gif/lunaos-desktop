// Modern System Settings — Appearance, Spotlight, Drivers and App Compatibility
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
                    { id: "spotlight", label: "Spotlight", icon: "../assets/app-icons/search.svg" },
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
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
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
                     : root.section === "spotlight" ? "Spotlight"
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
                            model: ["#0A84FF", "#32ADE6", "#5E5CE6", "#30D158", "#FF6482", "#FFB340"]
                            delegate: Rectangle {
                                width: 22; height: 22; radius: 11; color: modelData
                                border.width: luna.accentIndex === index ? 2 : 0; border.color: Theme.text
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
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

            // SPOTLIGHT CUSTOMIZATION
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.section === "spotlight"
                spacing: 12

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 122
                    panelRadius: 14

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 15; spacing: 9
                        ColumnLayout {
                            spacing: 2
                            Text { text: "Surface style"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: "Choose a subtle glass treatment for the launcher."; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: [
                                    { label: "Frost", desc: "Clear glass", color: "#75BFE8" },
                                    { label: "Aurora", desc: "Cool spectrum", color: "#8278E8" },
                                    { label: "Slate", desc: "Quiet contrast", color: "#70839C" }
                                ]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 52
                                    radius: 11
                                    color: luna.spotlightStyle === index ? Theme.accentSoft : Theme.controlBg
                                    border.color: luna.spotlightStyle === index ? Theme.accent : Theme.border
                                    border.width: 1
                                    RowLayout {
                                        anchors.fill: parent; anchors.leftMargin: 9; spacing: 8
                                        Rectangle {
                                            width: 24; height: 24; radius: 8
                                            gradient: Gradient {
                                                GradientStop { position: 0.0; color: Qt.lighter(modelData.color, 1.3) }
                                                GradientStop { position: 1.0; color: modelData.color }
                                            }
                                            border.color: "#55FFFFFF"; border.width: 1
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            Text { text: modelData.label; color: Theme.text; font.pixelSize: 11; font.weight: Font.DemiBold }
                                            Text { text: modelData.desc; color: Theme.textMuted; font.pixelSize: 9 }
                                        }
                                    }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: luna.spotlightStyle = index }
                                }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 92
                    panelRadius: 14

                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 15; spacing: 8
                        Text { text: "Panel width"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: ["Compact", "Balanced", "Wide"]
                                delegate: Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 34
                                    radius: 10
                                    color: luna.spotlightWidth === index ? Theme.accentSoft : Theme.controlBg
                                    border.color: luna.spotlightWidth === index ? Theme.accent : Theme.border
                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: luna.spotlightWidth === index ? Theme.text : Theme.textMuted
                                        font.pixelSize: 11
                                        font.weight: luna.spotlightWidth === index ? Font.DemiBold : Font.Medium
                                    }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: luna.spotlightWidth = index }
                                }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 76
                    panelRadius: 14

                    RowLayout {
                        anchors.fill: parent; anchors.margins: 15; spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Text { text: "Quick suggestions"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: "Show favourite apps and actions before you type."; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                        Rectangle {
                            width: 42; height: 24; radius: 12
                            color: luna.spotlightSuggestions ? Theme.accent : Theme.controlBg
                            border.color: luna.spotlightSuggestions ? Theme.accent : Theme.border
                            Rectangle {
                                width: 18; height: 18; radius: 9
                                y: 3
                                x: luna.spotlightSuggestions ? 21 : 3
                                color: "#FFFFFF"
                                Behavior on x { NumberAnimation { duration: Theme.motionFast } }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: luna.spotlightSuggestions = !luna.spotlightSuggestions }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 88
                    panelRadius: 14

                    RowLayout {
                        anchors.fill: parent; anchors.margins: 15; spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 3
                            Text { text: "Clipboard history"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: "Opt in to collect up to 30 recent text clips in memory for 8 hours."; color: Theme.textMuted; font.pixelSize: 10; wrapMode: Text.WordWrap }
                        }
                        Rectangle {
                            width: 42; height: 24; radius: 12
                            color: clipboardService.enabled ? Theme.accent : Theme.controlBg
                            border.color: clipboardService.enabled ? Theme.accent : Theme.border
                            Rectangle {
                                width: 18; height: 18; radius: 9
                                y: 3
                                x: clipboardService.enabled ? 21 : 3
                                color: "#FFFFFF"
                                Behavior on x { NumberAnimation { duration: Theme.motionFast } }
                            }
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: clipboardService.setEnabled(!clipboardService.enabled) }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: "Open with Super + Space. Use Command + 1 / 2 / 3 / 4 to switch between Applications, Files, Actions and Clipboard. File search matches names in your home folder and does not read file contents."
                    color: Theme.textMuted
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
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
