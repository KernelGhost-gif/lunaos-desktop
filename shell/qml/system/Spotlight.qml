// Detached Two-Part Glassy Spotlight Search Bar
// Combines upstream opt-in clipboard/file search + spotlight-*.svg icons
// with mineral glass palette tinting and exact two-part pill silhouette.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property bool opened: false
    property string query: ""
    property string mode: "all" // all, apps, files, actions, clipboard
    property int selectedIndex: 0
    property var fileResults: []

    signal closed()
    signal launchApp(string appId)
    signal lockRequested()

    anchors.fill: parent
    visible: opened || opacity > 0.01
    enabled: opened
    opacity: opened ? 1 : 0
    z: 2500

    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }

    onOpenedChanged: {
        if (opened) {
            query = ""
            mode = "all"
            selectedIndex = 0
            fileResults = []
            Qt.callLater(() => searchInput.forceActiveFocus())
        }
    }

    onQueryChanged: {
        if (mode === "files") {
            fileResults = filesService.searchFiles(query)
        }
    }

    readonly property var categoryRows: [
        { id: "apps",      title: "Applications", sub: "Open apps & tools",              shortcut: "Ctrl+1", svg: "../assets/icons/spotlight-applications.svg" },
        { id: "files",     title: "Files",        sub: "Search your home directory",     shortcut: "Ctrl+2", svg: "../assets/icons/spotlight-files.svg" },
        { id: "actions",   title: "Actions",      sub: "Theme, wallpaper, lock & prefs", shortcut: "Ctrl+3", svg: "../assets/icons/spotlight-actions.svg" },
        { id: "clipboard", title: "Clipboard",    sub: "Opt-in session history",         shortcut: "Ctrl+4", svg: "../assets/icons/spotlight-clipboard.svg" }
    ]

    readonly property var appEntries: [
        { id: "files",    title: "Files",     sub: "Browse local folders",            hint: "App", svg: "../assets/icons/spotlight-files.svg" },
        { id: "apps",     title: "Apps",      sub: "Flatpak, Ubuntu, Debian & X11",   hint: "App", svg: "../assets/icons/spotlight-applications.svg" },
        { id: "privacy",  title: "Privacy",   sub: "Permissions & activity",          hint: "App", svg: "../assets/icons/shield.svg" },
        { id: "notes",    title: "Notes",     sub: "Write and organize notes",        hint: "App", svg: "../assets/icons/info.svg" },
        { id: "photos",   title: "Photos",    sub: "Wallpapers & gallery",            hint: "App", svg: "../assets/icons/camera.svg" },
        { id: "music",    title: "Music",     sub: "Audio player",                    hint: "App", svg: "../assets/icons/info.svg" },
        { id: "terminal", title: "Terminal",  sub: "Interactive command shell",       hint: "App", svg: "../assets/icons/terminal.svg" },
        { id: "settings", title: "Settings",  sub: "Glass themes, accounts & hardware", hint: "App", svg: "../assets/icons/settings.svg" },
        { id: "about",    title: "About",     sub: "System information",              hint: "App", svg: "../assets/icons/info.svg" }
    ]

    readonly property var actionEntries: [
        { id: "__palette",   title: "Cycle Glass Palette",       sub: "Current: " + Theme.p.name,      hint: "Theme",    svg: "../assets/icons/spotlight-actions.svg" },
        { id: "__wallpaper", title: "Next Wallpaper",            sub: "Rotate bundled wallpapers",     hint: "Theme",    svg: "../assets/icons/camera.svg" },
        { id: "__theme",     title: "Toggle Dark / Light",       sub: "Switch glass surface polarity", hint: "Theme",    svg: "../assets/icons/spotlight-actions.svg" },
        { id: "__rail",      title: "Switch Rail / Dock",        sub: luna.useLeftRail ? "Move to Bottom Dock" : "Move to Left Rail", hint: "Layout", svg: "../assets/icons/sliders.svg" },
        { id: "__lock",      title: "Lock Session",              sub: "Require account password",      hint: "Security", svg: "../assets/icons/lock.svg" }
    ]

    function currentRows() {
        const q = query.trim().toLowerCase()
        if (mode === "all" && q.length === 0) {
            return categoryRows
        }
        if (mode === "apps" || (mode === "all" && q.length > 0)) {
            const matchedBuiltin = appEntries.filter(a => q.length === 0 || a.title.toLowerCase().indexOf(q) >= 0 || a.sub.toLowerCase().indexOf(q) >= 0)
            const matchedDesktop = appStore.installedApps
                .filter(a => {
                    if (q.length === 0) return mode === "apps"
                    return a.name.toLowerCase().indexOf(q) >= 0
                        || a.comment.toLowerCase().indexOf(q) >= 0
                        || a.categories.toLowerCase().indexOf(q) >= 0
                })
                .slice(0, mode === "apps" ? 8 : 5)
                .map(a => ({
                    id: "__desktop:" + a.desktopPath,
                    title: a.name,
                    sub: a.comment.length > 0 ? a.comment : a.source,
                    hint: a.source,
                    desktopPath: a.desktopPath,
                    svg: a.iconPath && a.iconPath.length > 0 ? a.iconPath : "../assets/icons/spotlight-applications.svg"
                }))
            const combinedApps = matchedBuiltin.concat(matchedDesktop).slice(0, 10)
            if (mode === "apps") return combinedApps
            const matchedActions = actionEntries.filter(a => a.title.toLowerCase().indexOf(q) >= 0 || a.sub.toLowerCase().indexOf(q) >= 0)
            return combinedApps.concat(matchedActions).slice(0, 10)
        }
        if (mode === "files") {
            const source = q.length > 0 ? fileResults : filesService.entries
            return source.slice(0, 6).map(e => ({
                id: "__file:" + (e.path !== undefined ? e.path : ""),
                title: e.name !== undefined ? e.name : (e.title !== undefined ? e.title : ""),
                sub: e.size !== undefined ? (e.size + " · " + e.modified) : (e.sub !== undefined ? e.sub : ""),
                hint: e.isDir ? "Folder" : "File",
                isDir: e.isDir === true,
                path: e.path !== undefined ? e.path : "",
                svg: "../assets/icons/spotlight-files.svg"
            }))
        }
        if (mode === "actions") {
            return actionEntries.filter(a => q.length === 0 || a.title.toLowerCase().indexOf(q) >= 0)
        }
        if (mode === "clipboard") {
            if (!clipboardService.enabled) {
                return [{ id: "__clip_enable", title: "Enable Clipboard History", sub: "Opt-in, session-only, auto-expires", hint: "Enable", svg: "../assets/icons/spotlight-clipboard.svg" }]
            }
            if (clipboardService.items.length === 0) {
                return [{ id: "__noop", title: "Clipboard is empty", sub: "Copied text stays in memory only", hint: "—", svg: "../assets/icons/spotlight-clipboard.svg" }]
            }
            return clipboardService.items
                .map((c, idx) => ({ id: "__clip:" + idx, title: c.title, sub: c.sub, hint: "Copy", clipIndex: idx, svg: "../assets/icons/spotlight-clipboard.svg" }))
                .filter(c => q.length === 0 || c.title.toLowerCase().indexOf(q) >= 0)
                .slice(0, 6)
        }
        return categoryRows
    }

    function openMode(nextMode) {
        mode = nextMode
        selectedIndex = 0
        if (nextMode === "files") {
            fileResults = filesService.searchFiles(query)
        }
        Qt.callLater(() => searchInput.forceActiveFocus())
    }

    function activateRow(row) {
        if (!row || row.id === "__noop") return
        if (mode === "all" && query.trim().length === 0 && (row.id === "apps" || row.id === "files" || row.id === "actions" || row.id === "clipboard")) {
            openMode(row.id)
            return
        }
        if (row.id === "__clip_enable") {
            clipboardService.setEnabled(true)
            return
        }
        root.closed()
        if (row.id === "__palette") luna.cyclePalette()
        else if (row.id === "__wallpaper") luna.cycleWallpaper()
        else if (row.id === "__theme") luna.toggleAppearance()
        else if (row.id === "__rail") luna.useLeftRail = !luna.useLeftRail
        else if (row.id === "__lock") root.lockRequested()
        else if (row.id.indexOf("__desktop:") === 0) {
            appStore.launchDesktopApp(row.desktopPath)
        } else if (row.id.indexOf("__file:") === 0) {
            if (row.isDir && row.path.length > 0) filesService.openPath(row.path)
            else if (row.path.length > 0) filesService.openFile(row.path)
            root.launchApp("files")
        } else if (row.id.indexOf("__clip:") === 0) {
            clipboardService.copyItem(row.clipIndex)
        } else {
            root.launchApp(row.id)
        }
    }

    // Soft dimmed backdrop (keeps hero clock readable above Spotlight)
    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha("#030608", 0.36)
        TapHandler { onTapped: root.closed() }
    }

    // Detached Two-Part Container (sits cleanly below the hero clock)
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.28)
        width: Math.min(620, parent.width - 48)
        spacing: 10
        scale: root.opened ? 1.0 : 0.96
        Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack; easing.overshoot: 1.06 } }

        // PART 1: Detached Glassy Full-Pill Search Bar
        Item {
            width: parent.width
            height: 68

            WindowShadow { anchors.fill: parent; shadowRadius: 34; intensity: 0.95 }

            Rectangle {
                anchors.fill: parent
                radius: 34
                color: Theme.spotlightBg
                border.color: Theme.spotlightRim
                border.width: 1

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 2
                    height: 30
                    radius: 32
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.withAlpha("#FFFFFF", 0.14) }
                        GradientStop { position: 1.0; color: "#00FFFFFF" }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 24
                    anchors.rightMargin: 22
                    spacing: 12

                    Rectangle {
                        visible: root.mode !== "all"
                        height: 34
                        width: modeChipLbl.implicitWidth + 22
                        radius: 17
                        color: Theme.accentSoft
                        border.color: Theme.accentBorder
                        border.width: 1
                        Text {
                            id: modeChipLbl
                            anchors.centerIn: parent
                            text: root.mode === "apps" ? "apps" : root.mode === "files" ? "files" : root.mode === "actions" ? "do" : "clip"
                            color: Theme.accentHero
                            font.family: Theme.monoFont
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }
                        TapHandler { onTapped: { root.mode = "all"; root.selectedIndex = 0 } }
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        text: root.query
                        onTextChanged: { root.query = text; root.selectedIndex = 0 }
                        font.family: Theme.uiFont
                        font.pixelSize: 24
                        font.weight: Font.Normal
                        color: Theme.text
                        selectionColor: Theme.accentSoft
                        clip: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.mode === "all" ? "Search LunaOS…"
                                 : root.mode === "apps" ? "Search Applications…"
                                 : root.mode === "files" ? "Search Files…"
                                 : root.mode === "actions" ? "Run an action…"
                                 : "Search Clipboard…"
                            color: Theme.textDim
                            font: parent.font
                            visible: parent.text.length === 0
                        }

                        Keys.onEscapePressed: {
                            if (root.mode !== "all") { root.mode = "all"; root.query = ""; root.selectedIndex = 0 }
                            else root.closed()
                        }
                        Keys.onDownPressed: {
                            const n = root.currentRows().length
                            if (n > 0) root.selectedIndex = (root.selectedIndex + 1) % n
                        }
                        Keys.onUpPressed: {
                            const n = root.currentRows().length
                            if (n > 0) root.selectedIndex = (root.selectedIndex + n - 1) % n
                        }
                        Keys.onReturnPressed: {
                            const rows = root.currentRows()
                            if (rows.length > 0) root.activateRow(rows[Math.min(root.selectedIndex, rows.length - 1)])
                        }
                    }

                    Rectangle {
                        width: 10; height: 10; radius: 5
                        color: Theme.accent
                        opacity: 0.90
                    }
                }
            }
        }

        // PART 2: Detached Rounded Glass Results Card
        Item {
            width: parent.width
            height: resultsCard.implicitHeight

            WindowShadow { anchors.fill: parent; shadowRadius: 28; intensity: 0.88 }

            Rectangle {
                id: resultsCard
                width: parent.width
                implicitHeight: resultsCol.implicitHeight + 24
                radius: 28
                color: Theme.spotlightBg
                border.color: Theme.spotlightRim
                border.width: 1

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                    anchors.margins: 2
                    height: 26
                    radius: 26
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.withAlpha("#FFFFFF", 0.09) }
                        GradientStop { position: 1.0; color: "#00FFFFFF" }
                    }
                }

                Column {
                    id: resultsCol
                    width: parent.width - 20
                    x: 10
                    y: 12
                    spacing: 3

                    Repeater {
                        model: root.currentRows()
                        delegate: Rectangle {
                            width: resultsCol.width
                            height: 52
                            radius: 16
                            readonly property bool isSelected: index === root.selectedIndex
                            color: isSelected ? Theme.withAlpha(Theme.accent, 0.24) : "transparent"
                            border.color: isSelected ? Theme.accentBorder : "transparent"
                            border.width: isSelected ? 1 : 0
                            Behavior on color { ColorAnimation { duration: Theme.motionFast } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 18
                                anchors.rightMargin: 20
                                spacing: 16

                                Image {
                                    width: 21; height: 21
                                    source: modelData.svg !== undefined ? modelData.svg : "../assets/icons/spotlight-applications.svg"
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                    opacity: isSelected ? 1.0 : 0.82
                                }

                                Text {
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                    text: modelData.title
                                    color: Theme.text
                                    font.family: Theme.uiFont
                                    font.pixelSize: 17
                                    font.weight: Font.Medium
                                }

                                Text {
                                    text: modelData.shortcut !== undefined ? modelData.shortcut
                                         : (modelData.hint !== undefined ? modelData.hint : "")
                                    color: isSelected ? Theme.accentHero : Theme.textDim
                                    font.family: Theme.monoFont
                                    font.pixelSize: 14
                                }
                            }

                            HoverHandler {
                                id: rHover
                                cursorShape: Qt.PointingHandCursor
                                onHoveredChanged: { if (hovered) root.selectedIndex = index }
                            }
                            TapHandler { onTapped: root.activateRow(modelData) }
                        }
                    }
                }
            }
        }
    }

    Shortcut { sequence: "Ctrl+1"; enabled: root.opened; onActivated: root.openMode("apps") }
    Shortcut { sequence: "Ctrl+2"; enabled: root.opened; onActivated: root.openMode("files") }
    Shortcut { sequence: "Ctrl+3"; enabled: root.opened; onActivated: root.openMode("actions") }
    Shortcut { sequence: "Ctrl+4"; enabled: root.opened; onActivated: root.openMode("clipboard") }
}
