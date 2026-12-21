// LunaOS Spotlight — Tahoe-inspired browse modes with restrained glass surfaces
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root

    property bool opened: false
    property string query: ""
    property string mode: "browse"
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

    readonly property var browseModes: [
        { id: "applications", label: "Applications", icon: "../assets/icons/spotlight-applications.svg", shortcut: "⌘ 1" },
        { id: "files", label: "Files", icon: "../assets/icons/spotlight-files.svg", shortcut: "⌘ 2" },
        { id: "actions", label: "Actions", icon: "../assets/icons/spotlight-actions.svg", shortcut: "⌘ 3" },
        { id: "clipboard", label: "Clipboard", icon: "../assets/icons/spotlight-clipboard.svg", shortcut: "⌘ 4" }
    ]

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

    readonly property string modeTitle: {
        switch (mode) {
        case "applications": return "Applications"
        case "files": return "Files"
        case "actions": return "Actions"
        case "clipboard": return "Clipboard"
        default: return "Browse"
        }
    }

    readonly property var visibleResults: buildResults()

    function matches(item, needle) {
        return item.title.toLowerCase().indexOf(needle) >= 0
            || item.sub.toLowerCase().indexOf(needle) >= 0
    }

    function buildResults() {
        const needle = query.trim().toLowerCase()

        if (mode === "applications") {
            return appEntries.filter(item => needle.length === 0 || matches(item, needle))
        }
        if (mode === "actions") {
            return actionEntries.filter(item => needle.length === 0 || matches(item, needle))
        }
        if (mode === "files") {
            return fileResults
        }
        if (mode === "clipboard" && clipboardService.enabled) {
            return clipboardService.items.map((item, index) => ({
                id: "clipboard-" + index,
                title: item.title,
                sub: item.sub,
                badge: "CLIP",
                icon: "../assets/icons/spotlight-clipboard.svg",
                kind: "clipboard",
                clipIndex: index
            })).filter(item => needle.length === 0 || matches(item, needle))
        }

        if (mode === "browse") {
            return browseModes
        }
        return []
    }

    function openMode(nextMode) {
        mode = nextMode
        selectedIndex = 0
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    function activateEntry(entry) {
        if (!entry) return

        if (mode === "browse") {
            openMode(entry.id)
            return
        }

        if (entry.kind === "app") {
            root.closed()
            root.launchApp(entry.id)
        } else if (entry.kind === "file") {
            root.closed()
            filesService.openFile(entry.path)
        } else if (entry.kind === "clipboard") {
            clipboardService.copyItem(entry.clipIndex)
        } else if (entry.kind === "action") {
            root.closed()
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

    function returnToBrowse() {
        mode = "browse"
        selectedIndex = 0
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    onOpenedChanged: {
        if (opened) {
            query = ""
            mode = "browse"
            fileResults = []
            selectedIndex = 0
            Qt.callLater(() => searchInput.forceActiveFocus())
        } else {
            fileSearchTimer.stop()
        }
    }

    onQueryChanged: {
        selectedIndex = 0
        if (mode === "files" && query.trim().length >= 2) {
            fileSearchTimer.restart()
        } else {
            fileSearchTimer.stop()
            if (mode === "files") fileResults = []
        }
    }

    onModeChanged: {
        selectedIndex = 0
        if (mode === "files" && query.trim().length >= 2) {
            fileSearchTimer.restart()
        } else {
            fileSearchTimer.stop()
            if (mode !== "files") fileResults = []
        }
    }

    onVisibleResultsChanged: {
        if (selectedIndex >= visibleResults.length)
            selectedIndex = Math.max(0, visibleResults.length - 1)
    }

    Timer {
        id: fileSearchTimer
        interval: 180
        repeat: false
        onTriggered: {
            if (root.opened && root.mode === "files" && root.query.trim().length >= 2)
                root.fileResults = filesService.searchFiles(root.query)
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#72040812"
        TapHandler { onTapped: root.closed() }
    }

    Column {
        id: spotlightStack
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(46, Math.round(parent.height * 0.12))
        width: Math.min(Theme.spotlightWidth, parent.width - 40)
        spacing: 16

        // Independent search capsule — intentionally distinct from the browse panel.
        Rectangle {
            id: searchCapsule
            width: parent.width
            height: 88
            radius: 44
            color: Theme.spotlightSearchSurface
            border.color: Theme.spotlightBorder
            border.width: 1
            clip: true

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 54
                anchors.rightMargin: 54
                height: 1
                color: Theme.spotlightSheen
                opacity: 0.8
            }

            Row {
                anchors.fill: parent
                anchors.leftMargin: 27
                anchors.rightMargin: 22
                spacing: 20

                // Native QML magnifier: no image-provider glyph or text fallback.
                Item {
                    width: 28
                    height: 88
                    Rectangle {
                        x: 3
                        y: 31
                        width: 18
                        height: 18
                        radius: 9
                        color: "transparent"
                        border.color: Theme.text
                        border.width: 2.1
                    }
                    Rectangle {
                        x: 19
                        y: 49
                        width: 10
                        height: 2.2
                        radius: 1.1
                        color: Theme.text
                        rotation: 45
                    }
                }

                TextInput {
                    id: searchInput
                    width: parent.width - 112
                    height: parent.height
                    text: root.query
                    onTextEdited: root.query = text
                    font.family: Theme.uiFont
                    font.pixelSize: 22
                    color: Theme.text
                    selectionColor: Theme.accent
                    selectedTextColor: Theme.accentText
                    verticalAlignment: TextInput.AlignVCenter
                    selectByMouse: true
                    clip: true

                    Text {
                        anchors.fill: parent
                        verticalAlignment: Text.AlignVCenter
                        text: "Spotlight Search"
                        color: Theme.textDim
                        font: parent.font
                        visible: parent.text.length === 0
                    }

                    Keys.onPressed: function(event) {
                        if (event.key === Qt.Key_Escape) {
                            if (root.mode !== "browse") root.returnToBrowse()
                            else root.closed()
                            event.accepted = true
                        } else if (event.key === Qt.Key_Down) {
                            root.selectedIndex = root.visibleResults.length > 0 ? Math.min(root.visibleResults.length - 1, root.selectedIndex + 1) : 0
                            event.accepted = true
                        } else if (event.key === Qt.Key_Up) {
                            root.selectedIndex = Math.max(0, root.selectedIndex - 1)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Right && root.mode === "browse") {
                            root.openMode(root.browseModes[Math.max(0, root.selectedIndex)].id)
                            event.accepted = true
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            if (root.visibleResults.length > 0)
                                root.activateEntry(root.visibleResults[root.selectedIndex])
                            event.accepted = true
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.query.length > 0
                    text: "×"
                    color: Theme.textDim
                    font.pixelSize: 24
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.query = ""
                            searchInput.forceActiveFocus()
                        }
                    }
                }
            }
        }

        // Four tall browse rows in their own glass card, matching the supplied reference.
        Rectangle {
            id: browserPanel
            width: parent.width
            height: root.mode === "browse"
                ? 328
                : (root.mode === "clipboard" && !clipboardService.enabled ? 242
                    : Math.min(520, 104 + Math.max(1, Math.min(6, root.visibleResults.length)) * 62))
            radius: 28
            color: Theme.spotlightSurface
            border.color: Theme.spotlightBorder
            border.width: 1
            clip: true
            visible: true

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 34
                anchors.rightMargin: 34
                height: 1
                color: Theme.spotlightSheen
                opacity: 0.6
            }

            Column {
                anchors.fill: parent
                anchors.margins: 10
                spacing: 0
                visible: root.mode === "browse"

                Repeater {
                    model: root.browseModes
                    delegate: Rectangle {
                        width: browserPanel.width - 20
                        height: 77
                        radius: 17
                        color: index === root.selectedIndex ? Theme.spotlightRowHover : "transparent"

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 26
                            anchors.rightMargin: 30
                            spacing: 27

                            Image {
                                width: 34
                                height: 34
                                anchors.verticalCenter: parent.verticalCenter
                                source: modelData.icon
                                smooth: true
                                fillMode: Image.PreserveAspectFit
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.label
                                color: Theme.text
                                font.family: Theme.uiFont
                                font.pixelSize: 19
                                font.weight: Font.Medium
                            }

                            Item { width: 1; height: 1 }

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.shortcut
                                color: Theme.spotlightKeyText
                                font.family: Theme.uiFont
                                font.pixelSize: 19
                                font.weight: Font.Medium
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered) root.selectedIndex = index
                            }
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler { onTapped: root.openMode(modelData.id) }
                    }
                }
            }

            Column {
                anchors.fill: parent
                anchors.margins: 16
                spacing: 9
                visible: root.mode !== "browse"

                Row {
                    width: parent.width
                    height: 34
                    spacing: 8

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.modeTitle
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "⌘ " + (root.mode === "applications" ? "1" : root.mode === "files" ? "2" : root.mode === "actions" ? "3" : "4")
                        color: Theme.spotlightKeyText
                        font.pixelSize: 14
                    }

                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.returnToBrowse() }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.border
                }

                Item {
                    width: parent.width
                    height: parent.height - 52
                    visible: root.mode === "clipboard" && !clipboardService.enabled

                    Column {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: 9

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Clipboard history is off"
                        color: Theme.text
                        font.pixelSize: 16
                        font.weight: Font.DemiBold
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 30
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: "Enable it to browse recent text you copy. Entries stay in memory for up to 8 hours and are not written to disk."
                        color: Theme.textMuted
                        font.pixelSize: 11
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 168
                        height: 36
                        radius: 18
                        color: Theme.accent
                        Text {
                            anchors.centerIn: parent
                            text: "Enable Clipboard"
                            color: "#FFFFFF"
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: clipboardService.setEnabled(true) }
                    }
                    }
                }

                ListView {
                    id: resultList
                    width: parent.width
                    height: Math.max(0, parent.height - 52)
                    clip: true
                    spacing: 3
                    visible: !(root.mode === "clipboard" && !clipboardService.enabled)
                    model: root.visibleResults

                    delegate: Rectangle {
                        width: resultList.width
                        height: 58
                        radius: 12
                        color: index === root.selectedIndex ? Theme.spotlightRowHover : "transparent"

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 11

                            AppIcon {
                                width: 35
                                height: 35
                                anchors.verticalCenter: parent.verticalCenter
                                source: modelData.icon
                                fullArtwork: true
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 175
                                spacing: 2
                                Text {
                                    width: parent.width
                                    text: modelData.title
                                    color: Theme.text
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                }
                                Text {
                                    width: parent.width
                                    text: modelData.sub
                                    color: Theme.textMuted
                                    font.pixelSize: 10
                                    elide: Text.ElideMiddle
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.badge
                                color: Theme.textMuted
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }
                        }

                        HoverHandler {
                            onHoveredChanged: {
                                if (hovered) root.selectedIndex = index
                            }
                            cursorShape: Qt.PointingHandCursor
                        }
                        TapHandler {
                            onTapped: {
                                root.selectedIndex = index
                                root.activateEntry(modelData)
                            }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        visible: root.visibleResults.length === 0 && !(root.mode === "clipboard" && !clipboardService.enabled)
                        spacing: 5
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.mode === "files" && root.query.trim().length < 2
                                ? "Search your files"
                                : "No results found"
                            color: Theme.text
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.mode === "files"
                                ? "Enter at least two characters to search by filename."
                                : "Try a different search."
                            color: Theme.textMuted
                            font.pixelSize: 10
                        }
                    }
                }
            }
        }
    }
}
