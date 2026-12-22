// LunaOS Settings — Mineral Glass Customization, Layout, Accounts, Hardware & Apps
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

    // Floating frosted glass sidebar
    Rectangle {
        Layout.preferredWidth: 196
        Layout.fillHeight: true
        radius: 16
        color: Theme.sidebarBg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent; anchors.margins: 10; spacing: 4
            Repeater {
                model: [
                    { id: "appearance", label: "Appearance", icon: "settings" },
                    { id: "layout",     label: "Desktop & Widgets", icon: "sliders" },
                    { id: "accounts",   label: "Accounts & Login", icon: "lock" },
                    { id: "hardware",   label: "Hardware & Drivers", icon: "camera" },
                    { id: "compat",     label: "App Support", icon: "folder" }
                ]
                delegate: Rectangle {
                    Layout.fillWidth: true; height: 36; radius: 10
                    color: root.section === modelData.id ? Theme.accentSoft : "transparent"
                    border.color: root.section === modelData.id ? Theme.accentBorder : "transparent"
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; spacing: 10
                        Image { width: 14; height: 14; source: "image://lunaos-icons/" + modelData.icon; smooth: true; opacity: 0.9 }
                        Text { text: modelData.label; color: Theme.text; font.pixelSize: 13; font.weight: root.section === modelData.id ? Font.DemiBold : Font.Normal }
                    }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { root.section = modelData.id; accounts.clearError() } }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }

    Flickable {
        Layout.fillWidth: true
        Layout.fillHeight: true
        contentHeight: setCol.implicitHeight + 36
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: setCol
            width: parent.width - 28
            x: 14; y: 12
            spacing: 14

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: root.section === "appearance" ? "Appearance"
                         : root.section === "layout" ? "Desktop & Widgets"
                         : root.section === "accounts" ? "Accounts & Login"
                         : root.section === "hardware" ? "Hardware & Drivers" : "App Support"
                    color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold
                }
                Rectangle {
                    visible: root.section === "appearance"
                    width: 68; height: 28; radius: 14; color: Theme.controlBg
                    Text { anchors.centerIn: parent; text: "Reset"; color: Theme.textMuted; font.pixelSize: 11 }
                    TapHandler { onTapped: luna.resetCustomization() }
                }
            }

            // APPEARANCE: 5 curated mineral glass palettes, polarity, opacity, rim glow, 7 wallpapers
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.section === "appearance"
                spacing: 12

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 112; panelRadius: 16
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        Text { text: "Mineral Glass Palette"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            Repeater {
                                model: Theme.palettes
                                delegate: Rectangle {
                                    Layout.fillWidth: true; height: 50; radius: 13
                                    color: luna.accentIndex === index ? Theme.withAlpha(modelData.primary, 0.28) : Theme.controlBg
                                    border.color: luna.accentIndex === index ? modelData.hero : Theme.border
                                    border.width: luna.accentIndex === index ? 1.5 : 1
                                    Column {
                                        anchors.centerIn: parent; spacing: 4
                                        Row {
                                            anchors.horizontalCenter: parent.horizontalCenter; spacing: 4
                                            Rectangle { width: 12; height: 12; radius: 6; color: modelData.primary }
                                            Rectangle { width: 12; height: 12; radius: 6; color: modelData.hero }
                                            Rectangle { width: 12; height: 12; radius: 6; color: modelData.secondary }
                                        }
                                        Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.name; color: Theme.text; font.pixelSize: 10; font.weight: Font.Medium }
                                    }
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: luna.accentIndex = index }
                                }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 66; panelRadius: 16
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        Text { Layout.fillWidth: true; text: "Polarity"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Repeater {
                            model: [{ label: "Dark Glass", dark: true }, { label: "Light Glass", dark: false }]
                            delegate: Rectangle {
                                width: 92; height: 30; radius: 15
                                color: luna.darkMode === modelData.dark ? Theme.accent : Theme.controlBg
                                Text { anchors.centerIn: parent; text: modelData.label; color: luna.darkMode === modelData.dark ? "#0B1211" : Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                                TapHandler { onTapped: luna.darkMode = modelData.dark }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 112; panelRadius: 16
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Glass Density"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: Math.round(luna.glassOpacity * 100) + "%"; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 11 }
                        }
                        Slider {
                            Layout.fillWidth: true; from: 0.35; to: 0.95; value: luna.glassOpacity
                            onMoved: luna.glassOpacity = value
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Edge Luminance"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { text: Math.round(luna.rimGlow * 100) + "%"; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 11 }
                        }
                        Slider {
                            Layout.fillWidth: true; from: 0.15; to: 1.0; value: luna.rimGlow
                            onMoved: luna.rimGlow = value
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 146; panelRadius: 16
                    ColumnLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 8
                        Text { text: "Wallpaper"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        GridLayout {
                            Layout.fillWidth: true; columns: 4; columnSpacing: 8; rowSpacing: 8
                            Repeater {
                                model: ["Misty Pine", "Silk Dark", "Bridge Sunrise", "Bridge Night", "Bridge Dusk", "Bridge Day", "Silk Light"]
                                delegate: Rectangle {
                                    Layout.fillWidth: true; height: 38; radius: 11
                                    color: luna.wallpaperIndex === index ? Theme.accentSoft : Theme.controlBg
                                    border.color: luna.wallpaperIndex === index ? Theme.accentHero : Theme.border
                                    Text { anchors.centerIn: parent; text: modelData; color: Theme.text; font.pixelSize: 11 }
                                    TapHandler { onTapped: luna.wallpaperIndex = index }
                                }
                            }
                        }
                    }
                }
            }

            // DESKTOP & WIDGETS
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.section === "layout"
                spacing: 12

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: 68; panelRadius: 16
                    RowLayout {
                        anchors.fill: parent; anchors.margins: 16; spacing: 10
                        Text { Layout.fillWidth: true; text: "Shell Navigation"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                        Repeater {
                            model: [{ label: "Left Rail", rail: true }, { label: "Bottom Dock", rail: false }]
                            delegate: Rectangle {
                                width: 102; height: 30; radius: 15
                                color: luna.useLeftRail === modelData.rail ? Theme.accent : Theme.controlBg
                                Text { anchors.centerIn: parent; text: modelData.label; color: luna.useLeftRail === modelData.rail ? "#0B1211" : Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                                TapHandler { onTapped: luna.useLeftRail = modelData.rail }
                            }
                        }
                    }
                }

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: toggleCol.implicitHeight + 16; panelRadius: 16
                    Column {
                        id: toggleCol
                        anchors.left: parent.left; anchors.right: parent.right; y: 8
                        Repeater {
                            model: [
                                { key: "clock",   label: "Center Hero Clock", on: luna.showHeroClock },
                                { key: "system",  label: "System Meters (real /proc & /sys)", on: luna.showSystemWidget },
                                { key: "tasks",   label: "Tasks Checklist", on: luna.showTasksWidget },
                                { key: "files",   label: "Recent Files", on: luna.showFilesWidget },
                                { key: "privacy", label: "Privacy Status", on: luna.showPrivacyWidget },
                                { key: "motion",  label: "Reduced Motion", on: luna.reducedMotion },
                                { key: "trans",   label: "Reduced Transparency", on: luna.reducedTransparency }
                            ]
                            delegate: Item {
                                width: toggleCol.width; height: 42
                                Text { anchors.left: parent.left; anchors.leftMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.label; color: Theme.text; font.pixelSize: 13 }
                                Rectangle {
                                    anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                                    width: 44; height: 24; radius: 12
                                    color: modelData.on ? Theme.accent : Theme.controlBg
                                    Rectangle {
                                        x: modelData.on ? 22 : 2; y: 2; width: 20; height: 20; radius: 10; color: "#FFFFFF"
                                        Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                                    }
                                    TapHandler {
                                        onTapped: {
                                            if (modelData.key === "clock") luna.showHeroClock = !luna.showHeroClock
                                            else if (modelData.key === "system") luna.showSystemWidget = !luna.showSystemWidget
                                            else if (modelData.key === "tasks") luna.showTasksWidget = !luna.showTasksWidget
                                            else if (modelData.key === "files") luna.showFilesWidget = !luna.showFilesWidget
                                            else if (modelData.key === "privacy") luna.showPrivacyWidget = !luna.showPrivacyWidget
                                            else if (modelData.key === "motion") luna.reducedMotion = !luna.reducedMotion
                                            else if (modelData.key === "trans") luna.reducedTransparency = !luna.reducedTransparency
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ACCOUNTS & LOGIN (PBKDF2-HMAC-SHA256 310k rounds, strict 0600 permissions)
            ColumnLayout {
                Layout.fillWidth: true
                visible: root.section === "accounts"
                spacing: 12

                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: accHdr.implicitHeight + 28; panelRadius: 16
                    RowLayout {
                        id: accHdr
                        anchors.fill: parent; anchors.margins: 14; spacing: 12
                        Rectangle {
                            width: 44; height: 44; radius: 22
                            color: Theme.accentSoft; border.color: Theme.accentBorder; border.width: 1
                            Text {
                                anchors.centerIn: parent
                                text: accounts.activeDisplayName.slice(0, 1).toUpperCase()
                                color: Theme.accentHero; font.pixelSize: 18; font.weight: Font.Bold
                            }
                        }
                        Column {
                            Layout.fillWidth: true; spacing: 2
                            Text { text: accounts.activeDisplayName; color: Theme.text; font.pixelSize: 14; font.weight: Font.Bold }
                            Text {
                                text: accounts.activeUsername.length > 0
                                    ? "@" + accounts.activeUsername + (accounts.activeIsAdmin ? " · Admin" : " · Standard")
                                    : "Preview session (create account on lock screen)"
                                color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 11
                            }
                        }
                        Rectangle {
                            width: 108; height: 30; radius: 15; color: Theme.accentSoft; border.color: Theme.accentBorder; border.width: 1
                            Text { anchors.centerIn: parent; text: "Lock Screen"; color: Theme.accentHero; font.pixelSize: 12; font.weight: Font.DemiBold }
                            TapHandler { onTapped: accounts.lockSession() }
                        }
                    }
                }

                // Existing accounts list
                GlassPanel {
                    Layout.fillWidth: true; Layout.preferredHeight: Math.max(54, accListCol.implicitHeight); panelRadius: 16
                    Column {
                        id: accListCol
                        anchors.left: parent.left; anchors.right: parent.right
                        Text {
                            visible: accounts.accounts.length === 0
                            width: accListCol.width; height: 54
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: "No local accounts created yet — click Lock Screen to set up."
                            color: Theme.textDim; font.pixelSize: 12
                        }
                        Repeater {
                            model: accounts.accounts
                            delegate: Item {
                                width: accListCol.width; height: 52
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 10
                                    Text { Layout.fillWidth: true; text: modelData.displayName + "  (@" + modelData.username + ")"; color: Theme.text; font.pixelSize: 13 }
                                    StatusPill { text: modelData.isAdmin ? "Admin" : "Standard"; tone: modelData.isAdmin ? "accent" : "neutral" }
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true; wrapMode: Text.WordWrap
                    text: "Security: local shell accounts use OpenSSL PBKDF2-HMAC-SHA256 (310,000 rounds), 16-byte CSPRNG salts, constant-time compare, exponential lockout, and 0600 file permissions. Full-disk encryption & PAM belong to the base OS."
                    color: Theme.textDim; font.pixelSize: 11
                }
            }

            // HARDWARE & DRIVERS
            GlassPanel {
                Layout.fillWidth: true; Layout.preferredHeight: drvCol.implicitHeight
                visible: root.section === "hardware"; panelRadius: 16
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
                            StatusPill { id: dPill; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.detected ? "Active" : "Supported"; tone: modelData.detected ? "ok" : "accent" }
                        }
                    }
                }
            }

            // APP SUPPORT
            GlassPanel {
                Layout.fillWidth: true; Layout.preferredHeight: cmpCol.implicitHeight
                visible: root.section === "compat"; panelRadius: 16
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
                            StatusPill { id: cPill; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; text: modelData.available ? "Ready" : "Optional"; tone: modelData.available ? "ok" : "neutral" }
                        }
                    }
                }
            }
        }
    }
}
