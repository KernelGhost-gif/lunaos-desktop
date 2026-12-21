// macOS Spotlight-style Floating Search Overlay (Ctrl+Space / Ctrl+K)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property bool opened: false
    property string query: ""

    signal closed()
    signal launchApp(string appId)
    signal openPrompt()

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: opened ? 1 : 0
    z: 2500

    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }

    onOpenedChanged: {
        if (opened) {
            query = ""
            searchInput.forceActiveFocus()
        }
    }

    readonly property var entries: [
        { id: "privacy", title: "Privacy", sub: "App permissions & activity", badge: "Settings", icon: "../assets/app-icons/privacy.svg" },
        { id: "apps", title: "Apps & Compatibility", sub: "Flatpak, Ubuntu, Debian, AppImage & X11", badge: "Apps", icon: "../assets/app-icons/apps.svg" },
        { id: "files", title: "Files", sub: "Browse local folders and documents", badge: "App", icon: "../assets/app-icons/files.svg" },
        { id: "notes", title: "Notes", sub: "Write and organize quick notes", badge: "App", icon: "../assets/app-icons/notes.svg" },
        { id: "photos", title: "Photos", sub: "Gallery and desktop wallpapers", badge: "App", icon: "../assets/app-icons/photos.svg" },
        { id: "music", title: "Music", sub: "Local audio player", badge: "App", icon: "../assets/app-icons/music.svg" },
        { id: "terminal", title: "Terminal", sub: "Interactive command shell", badge: "App", icon: "../assets/app-icons/terminal.svg" },
        { id: "settings", title: "Settings", sub: "Appearance, hardware drivers & apps", badge: "Prefs", icon: "../assets/app-icons/settings.svg" },
        { id: "about", title: "About LunaOS", sub: "Version & system details", badge: "Info", icon: "../assets/app-icons/about.svg" }
    ]

    function filteredEntries() {
        const q = query.trim().toLowerCase()
        if (q.length === 0) return entries
        return entries.filter(e => e.title.toLowerCase().indexOf(q) >= 0 || e.sub.toLowerCase().indexOf(q) >= 0)
    }

    function activateEntry(id) {
        root.closed()
        if (id === "__prompt") root.openPrompt()
        else if (id === "__theme") luna.toggleAppearance()
        else root.launchApp(id)
    }

    Rectangle {
        anchors.fill: parent
        color: "#44000000"
        TapHandler { onTapped: root.closed() }
    }

    GlassPanel {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.19)
        width: Math.min(600, parent.width - 48)
        height: searchRow.height + resultsCol.implicitHeight + 22
        elevated: true
        panelRadius: 18

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            RowLayout {
                id: searchRow
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                Layout.leftMargin: 18
                Layout.rightMargin: 18
                spacing: 12

                Image {
                    width: 20
                    height: 20
                    source: "image://lunaos-icons/search"
                    smooth: true
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    text: root.query
                    onTextChanged: root.query = text
                    font.family: Theme.uiFont
                    font.pixelSize: 19
                    color: Theme.text
                    selectionColor: Theme.accent
                    clip: true

                    Text {
                        anchors.fill: parent
                        text: "Spotlight Search"
                        color: Theme.textDim
                        font: parent.font
                        visible: parent.text.length === 0
                    }

                    Keys.onEscapePressed: root.closed()
                    Keys.onReturnPressed: {
                        const list = root.filteredEntries()
                        if (list.length > 0) root.activateEntry(list[0].id)
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            Column {
                id: resultsCol
                Layout.fillWidth: true
                topPadding: 8
                bottomPadding: 8
                leftPadding: 8
                rightPadding: 8
                spacing: 3

                Repeater {
                    model: root.filteredEntries()
                    delegate: Rectangle {
                        width: resultsCol.width - 16
                        height: 48
                        radius: 11
                        color: (resHover.hovered || index === 0) ? Theme.accentSoft : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 12

                            AppIcon {
                                width: 32
                                height: 32
                                source: modelData.icon
                                fullArtwork: true
                            }

                            Column {
                                Layout.fillWidth: true
                                Text {
                                    text: modelData.title
                                    color: Theme.text
                                    font.family: Theme.uiFont
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }
                                Text {
                                    text: modelData.sub
                                    color: Theme.textMuted
                                    font.family: Theme.uiFont
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                }
                            }

                            StatusPill { text: modelData.badge; tone: index === 0 ? "accent" : "neutral" }
                        }

                        HoverHandler { id: resHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.activateEntry(modelData.id) }
                    }
                }
            }
        }
    }
}
