// LunaOS Spotlight — glass launcher, file finder and quick actions
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root

    property bool opened: false
    property string query: ""
    property string mode: "all"
    property int selectedIndex: 0
    property var fileResults: []

    signal closed()
    signal launchApp(string appId)
    signal openPrompt()

    anchors.fill: parent
    visible: opened || opacity > 0.01
    enabled: opened
    opacity: opened ? 1 : 0
    z: 2500

    Behavior on opacity {
        NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic }
    }

    readonly property var appEntries: [
        { id: "privacy", title: "Privacy", sub: "App permissions and activity", badge: "APP", icon: "../assets/app-icons/privacy.svg", kind: "app" },
        { id: "apps", title: "Apps & Compatibility", sub: "Installed apps and runtimes", badge: "APP", icon: "../assets/app-icons/apps.svg", kind: "app" },
        { id: "files", title: "Files", sub: "Browse folders and documents", badge: "APP", icon: "../assets/app-icons/files.svg", kind: "app" },
        { id: "notes", title: "Notes", sub: "Write and organize quick notes", badge: "APP", icon: "../assets/app-icons/notes.svg", kind: "app" },
        { id: "photos", title: "Photos", sub: "Gallery and desktop wallpapers", badge: "APP", icon: "../assets/app-icons/photos.svg", kind: "app" },
        { id: "music", title: "Music", sub: "Local audio player", badge: "APP", icon: "../assets/app-icons/music.svg", kind: "app" },
        { id: "terminal", title: "Terminal", sub: "Interactive command shell", badge: "APP", icon: "../assets/app-icons/terminal.svg", kind: "app" },
        { id: "settings", title: "Settings", sub: "Appearance, Spotlight and system options", badge: "APP", icon: "../assets/app-icons/settings.svg", kind: "app" },
        { id: "about", title: "About LunaOS", sub: "Version and system details", badge: "APP", icon: "../assets/app-icons/about.svg", kind: "app" }
    ]

    readonly property var actionEntries: [
        { id: "action-settings", title: "Open Settings", sub: "Change appearance and launcher preferences", badge: "ACTION", icon: "../assets/app-icons/settings.svg", kind: "action", action: "settings" },
        { id: "action-appearance", title: luna.darkMode ? "Switch to Light Appearance" : "Switch to Dark Appearance", sub: "Change the desktop theme", badge: "ACTION", icon: "../assets/app-icons/about.svg", kind: "action", action: "appearance" },
        { id: "action-wallpaper", title: "Next Wallpaper", sub: "Cycle to the next desktop wallpaper", badge: "ACTION", icon: "../assets/app-icons/photos.svg", kind: "action", action: "wallpaper" },
        { id: "action-privacy", title: "Open Privacy Center", sub: "Review app permissions and activity", badge: "ACTION", icon: "../assets/app-icons/privacy.svg", kind: "action", action: "privacy" },
        { id: "action-permission", title: "Request Permission", sub: "Open the permission review sheet", badge: "ACTION", icon: "../assets/app-icons/privacy.svg", kind: "action", action: "permission" }
    ]

    readonly property int resultAreaHeight: visibleResults.length > 0
        ? Math.min(9, visibleResults.length) * 56
        : 82

    readonly property var visibleResults: buildResults()

    function matches(item, needle) {
        return item.title.toLowerCase().indexOf(needle) >= 0
            || item.sub.toLowerCase().indexOf(needle) >= 0
    }

    function buildResults() {
        const needle = query.trim().toLowerCase()
        let results = []

        if (needle.length === 0) {
            if (mode === "apps") return appEntries
            if (mode === "actions") return actionEntries
            if (mode === "files") return []

            if (Theme.spotlightSuggestions) {
                results = appEntries.slice(0, 4).concat(actionEntries.slice(0, 2))
            }
            return results
        }

        if (mode === "all" || mode === "apps") {
            results = results.concat(appEntries.filter(item => matches(item, needle)).slice(0, 5))
        }
        if (mode === "all" || mode === "actions") {
            results = results.concat(actionEntries.filter(item => matches(item, needle)).slice(0, 3))
        }
        if ((mode === "all" || mode === "files") && query.trim().length >= 2) {
            results = results.concat(fileResults.slice(0, mode === "files" ? 9 : 4))
        }

        return results.slice(0, 9)
    }

    function setMode(nextMode) {
        mode = nextMode
        selectedIndex = 0
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    function focusSearch() {
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    function activateEntry(entry) {
        if (!entry) return
        root.closed()

        if (entry.kind === "app") {
            root.launchApp(entry.id)
        } else if (entry.kind === "file") {
            filesService.openFile(entry.path)
        } else if (entry.kind === "action") {
            switch (entry.action) {
            case "settings":
                root.launchApp("settings")
                break
            case "appearance":
                luna.toggleAppearance()
                break
            case "wallpaper":
                luna.cycleWallpaper()
                break
            case "privacy":
                root.launchApp("privacy")
                break
            case "permission":
                root.openPrompt()
                break
            }
        }
    }

    onOpenedChanged: {
        if (opened) {
            query = ""
            mode = "all"
            fileResults = []
            selectedIndex = 0
            Qt.callLater(() => searchInput.forceActiveFocus())
        } else {
            fileSearchTimer.stop()
        }
    }

    onQueryChanged: {
        selectedIndex = 0
        fileResults = []
        if (query.trim().length >= 2 && (mode === "all" || mode === "files")) {
            fileSearchTimer.restart()
        } else {
            fileSearchTimer.stop()
        }
    }

    onModeChanged: {
        selectedIndex = 0
        fileResults = []
        if (query.trim().length >= 2 && (mode === "all" || mode === "files")) {
            fileSearchTimer.restart()
        } else {
            fileSearchTimer.stop()
        }
    }

    onVisibleResultsChanged: {
        if (visibleResults.length === 0) {
            selectedIndex = 0
        } else {
            selectedIndex = Math.max(0, Math.min(selectedIndex, visibleResults.length - 1))
        }
    }

    Timer {
        id: fileSearchTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (root.opened && root.query.trim().length >= 2
                    && (root.mode === "all" || root.mode === "files")) {
                root.fileResults = filesService.searchFiles(root.query)
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#38030A18"
        TapHandler { onTapped: root.closed() }
    }

    Rectangle {
        id: panel
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(34, Math.round(parent.height * 0.15))
        width: Math.min(Theme.spotlightWidth, parent.width - 36)
        height: Math.min(parent.height - 68, 185 + root.resultAreaHeight)
        radius: 25
        color: Theme.spotlightSurface
        border.color: Theme.spotlightBorder
        border.width: 1
        clip: true
        scale: root.opened ? 1 : 0.975

        Behavior on scale {
            NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic }
        }

        // A fine, restrained aurora tint rather than a flat coloured panel.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.spotlightAccentGlow }
                GradientStop { position: 0.42; color: Theme.spotlightAuroraGlow }
                GradientStop { position: 1.0; color: "#00000000" }
            }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.leftMargin: 36
            anchors.rightMargin: 36
            height: 1
            color: Theme.spotlightSheen
            opacity: 0.9
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 0

            RowLayout {
                id: searchRow
                Layout.fillWidth: true
                Layout.preferredHeight: 58
                spacing: 12

                Image {
                    Layout.preferredWidth: 23
                    Layout.preferredHeight: 23
                    source: "image://lunaos-icons/search"
                    smooth: true
                }

                TextInput {
                    id: searchInput
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: root.query
                    onTextEdited: root.query = text
                    font.family: Theme.uiFont
                    font.pixelSize: 21
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    verticalAlignment: TextInput.AlignVCenter
                    selectByMouse: true
                    clip: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Search apps, files and actions"
                        color: Theme.textDim
                        font: parent.font
                        visible: parent.text.length === 0
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            root.closed()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            root.selectedIndex = root.visibleResults.length > 0 ? Math.min(root.visibleResults.length - 1, root.selectedIndex + 1) : 0
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            root.selectedIndex = Math.max(0, root.selectedIndex - 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (root.visibleResults.length > 0) {
                                root.activateEntry(root.visibleResults[root.selectedIndex])
                            }
                            event.accepted = true
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_0) {
                            root.setMode("all")
                            event.accepted = true
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_1) {
                            root.setMode("apps")
                            event.accepted = true
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_2) {
                            root.setMode("files")
                            event.accepted = true
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_3) {
                            root.setMode("actions")
                            event.accepted = true
                        }
                    }
                }

                Text {
                    visible: root.query.length > 0
                    text: "×"
                    color: Theme.textDim
                    font.pixelSize: 22
                    verticalAlignment: Text.AlignVCenter
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.query = ""
                            searchInput.forceActiveFocus()
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
                opacity: 0.75
            }

            RowLayout {
                id: modeRow
                Layout.fillWidth: true
                Layout.preferredHeight: 42
                spacing: 6

                Repeater {
                    model: [
                        { id: "all", label: "All", glyph: "⌘" },
                        { id: "apps", label: "Apps", glyph: "▦" },
                        { id: "files", label: "Files", glyph: "▤" },
                        { id: "actions", label: "Actions", glyph: "✦" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 31
                        radius: 11
                        color: root.mode === modelData.id ? Theme.accentSoft : "transparent"
                        border.color: root.mode === modelData.id ? Theme.accent : "transparent"
                        border.width: 0.8

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 7
                            Text {
                                text: modelData.glyph
                                color: root.mode === modelData.id ? Theme.accent : Theme.textMuted
                                font.pixelSize: 14
                                font.weight: Font.DemiBold
                            }
                            Text {
                                text: modelData.label
                                color: root.mode === modelData.id ? Theme.text : Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: root.mode === modelData.id ? Font.DemiBold : Font.Medium
                            }
                        }

                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.setMode(modelData.id) }
                    }
                }
            }

            Text {
                Layout.leftMargin: 5
                Layout.topMargin: 3
                Layout.bottomMargin: 7
                text: root.query.trim().length === 0
                    ? (root.mode === "all" ? "SUGGESTED" : root.mode.toUpperCase())
                    : "TOP RESULTS"
                color: Theme.textDim
                font.family: Theme.uiFont
                font.pixelSize: 9
                font.weight: Font.Bold
                font.letterSpacing: 1.1
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: root.resultAreaHeight

                ListView {
                    id: resultsList
                    anchors.fill: parent
                    clip: true
                    spacing: 2
                    model: root.visibleResults

                    delegate: Rectangle {
                        width: resultsList.width
                        height: 54
                        radius: 13
                        color: index === root.selectedIndex ? Theme.accentSoft : (resultHover.hovered ? Theme.cardBgHover : "transparent")
                        border.color: index === root.selectedIndex ? Theme.accent : "transparent"
                        border.width: 0.7

                        Behavior on color {
                            ColorAnimation { duration: Theme.motionFast }
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 11

                            AppIcon {
                                Layout.preferredWidth: 35
                                Layout.preferredHeight: 35
                                source: modelData.icon
                                fullArtwork: true
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.title
                                    color: Theme.text
                                    font.family: Theme.uiFont
                                    font.pixelSize: 12
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: modelData.sub
                                    color: Theme.textMuted
                                    font.family: Theme.uiFont
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                }
                            }

                            StatusPill {
                                text: modelData.badge
                                tone: modelData.kind === "action" ? "accent" : "neutral"
                            }
                        }

                        HoverHandler {
                            id: resultHover
                            cursorShape: Qt.PointingHandCursor
                            onHoveredChanged: {
                                if (hovered) root.selectedIndex = index
                            }
                        }
                        TapHandler {
                            onTapped: {
                                root.selectedIndex = index
                                root.activateEntry(modelData)
                            }
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    visible: root.visibleResults.length === 0
                    spacing: 5
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.query.trim().length === 0
                            ? (root.mode === "files" ? "Search your home folder" : "Start typing to search")
                            : "No matching results"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                    }
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        text: root.mode === "files" || root.mode === "all"
                            ? "Files are matched by name; their contents are not read."
                            : "Try another word or switch to a different category."
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 31
                spacing: 8

                Text {
                    text: root.mode === "files" || root.mode === "all"
                        ? "Local search · filename matching"
                        : "Local apps and quick actions"
                    color: Theme.textDim
                    font.family: Theme.uiFont
                    font.pixelSize: 9
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "↑ ↓  Navigate     ↵  Open     Esc  Close"
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 9
                }
            }
        }
    }
}
