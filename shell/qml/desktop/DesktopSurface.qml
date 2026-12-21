// LunaOS Desktop Surface — Menu Bar, Window Stage, External Wayland Layer, Dock
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property var openWindows: []
    property var activeApps: []
    property var externalWindowModel
    property int nextWindowZ: 20
    property string activeTitle: "Files"
    property bool spotlightOpen: false
    property bool controlCenterOpen: false
    property bool promptOpen: false

    function appSpec(appId) {
        const specs = {
            "privacy": { title: "Privacy", subtitle: "", icon: "../assets/app-icons/privacy.svg", component: privacyPage, w: 780, h: 520 },
            "files": { title: "Files", subtitle: "", icon: "../assets/app-icons/files.svg", component: filesPage, w: 780, h: 500 },
            "apps": { title: "Apps", subtitle: "", icon: "../assets/app-icons/apps.svg", component: appsPage, w: 760, h: 520 },
            "notes": { title: "Notes", subtitle: "", icon: "../assets/app-icons/notes.svg", component: notesPage, w: 760, h: 500 },
            "photos": { title: "Photos", subtitle: "", icon: "../assets/app-icons/photos.svg", component: photosPage, w: 760, h: 480 },
            "music": { title: "Music", subtitle: "", icon: "../assets/app-icons/music.svg", component: musicPage, w: 680, h: 460 },
            "terminal": { title: "Terminal", subtitle: "", icon: "../assets/app-icons/terminal.svg", component: terminalPage, w: 720, h: 460 },
            "settings": { title: "Settings", subtitle: "", icon: "../assets/app-icons/settings.svg", component: settingsPage, w: 760, h: 510 },
            "about": { title: "About LunaOS", subtitle: "", icon: "../assets/app-icons/about.svg", component: aboutPage, w: 248, h: 336 }
        }
        return specs[appId]
    }

    function launchApp(appId) {
        spotlightOpen = false
        controlCenterOpen = false

        for (let i = 0; i < openWindows.length; ++i) {
            if (openWindows[i].appId === appId) {
                activateAppWindow(openWindows[i])
                return
            }
        }

        const spec = appSpec(appId)
        if (!spec) return

        const maxW = Math.max(400, windowLayer.width - 28)
        const maxH = Math.max(300, windowLayer.height - 28)
        const w = Math.min(spec.w, maxW)
        const h = Math.min(spec.h, maxH)
        const offset = (openWindows.length % 5) * 28
        const x = Math.max(14, Math.min(windowLayer.width - w - 14, (windowLayer.width - w) / 2 - 40 + offset))
        const y = Math.max(18, Math.min(windowLayer.height - h - 18, 36 + offset))

        const win = appWindowComponent.createObject(windowLayer, {
            "appId": appId,
            "title": spec.title,
            "subtitle": spec.subtitle,
            "iconSource": spec.icon,
            "contentComponent": spec.component,
            "desktopController": root,
            "x": x,
            "y": y,
            "width": w,
            "height": h,
            "z": ++nextWindowZ
        })
        if (!win) return

        win.activated.connect(() => root.activateAppWindow(win))
        win.closed.connect(() => root.removeAppWindow(win))
        openWindows = openWindows.concat([win])
        refreshActiveApps()
        activateAppWindow(win)
    }

    function activateAppWindow(win) {
        if (!win) return
        for (let i = 0; i < openWindows.length; ++i) {
            openWindows[i].active = (openWindows[i] === win)
        }
        win.minimized = false
        win.z = ++nextWindowZ
        win.opacity = 1
        win.scale = 1
        activeTitle = win.title
    }

    function removeAppWindow(win) {
        const remaining = openWindows.filter(w => w !== win)
        openWindows = remaining
        win.destroy()
        refreshActiveApps()
        if (openWindows.length > 0) {
            activateAppWindow(openWindows[openWindows.length - 1])
        } else {
            activeTitle = "Files"
        }
    }

    function refreshActiveApps() {
        activeApps = openWindows.map(w => w.appId)
    }

    // Dynamic wallpaper
    Wallpaper {
        anchors.fill: parent
        wallpaperIndex: luna.wallpaperIndex
    }

    // Desktop widgets (Calendar, Weather, Photo) matching reference screenshot
    DesktopWidgets {
        anchors.left: parent.left
        anchors.leftMargin: 24
        anchors.top: parent.top
        anchors.topMargin: 44
        visible: !previewHideWidgets && root.openWindows.length === 0
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
    }

    // Click empty desktop to dismiss popovers
    TapHandler {
        onTapped: {
            root.controlCenterOpen = false
        }
    }

    // Internal shell windows stage
    Item {
        id: windowLayer
        anchors.fill: parent
        anchors.topMargin: Theme.menuBarHeight
        anchors.bottomMargin: Theme.dockHeight + 24
    }

    // External sandboxed Wayland client layer
    Item {
        id: externalWaylandLayer
        anchors.fill: parent
        anchors.topMargin: Theme.menuBarHeight
        anchors.bottomMargin: Theme.dockHeight + 24
        z: 1200

        Repeater {
            model: root.externalWindowModel
            delegate: WindowChrome {
                windowIndex: index
                shellSurface: model.shellSurface
                title: model.title
                appId: model.appId
                posX: model.windowX
                posY: model.windowY
                windowWidth: model.windowWidth
                windowHeight: model.windowHeight
                active: model.active
                minimized: model.minimized
                maximized: model.maximized
            }
        }
    }

    // macOS-style Top Menu Bar
    MenuBar {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        z: 2000
        activeTitle: root.activeTitle
        controlCenterOpen: root.controlCenterOpen
        onSpotlightClicked: {
            root.spotlightOpen = !root.spotlightOpen
            root.controlCenterOpen = false
        }
        onControlCenterClicked: {
            root.controlCenterOpen = !root.controlCenterOpen
            root.spotlightOpen = false
        }
        onAboutClicked: root.launchApp("about")
        onMenuLaunch: function(appId) { root.launchApp(appId) }
    }

    // Control Center popover
    ControlCenter {
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.top: parent.top
        anchors.topMargin: Theme.menuBarHeight + 8
        z: 2100
        opened: root.controlCenterOpen
        onOpenSettings: {
            root.controlCenterOpen = false
            root.launchApp("settings")
        }
    }

    // Floating Glass Dock
    Dock {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        z: 1900
        activeApps: root.activeApps
        onLaunchApp: function(appId) { root.launchApp(appId) }
        onSpotlightRequested: root.spotlightOpen = true
        onPromptRequested: root.promptOpen = true
    }

    // Spotlight launcher
    Spotlight {
        id: spotlight
        opened: root.spotlightOpen
        onClosed: root.spotlightOpen = false
        onLaunchApp: function(appId) { root.launchApp(appId) }
        onOpenPrompt: root.promptOpen = true
    }

    // Brokered permission sheet
    PermissionDialog {
        opened: root.promptOpen
        onClosed: root.promptOpen = false
    }

    // Keyboard shortcuts
    Shortcut {
        sequence: "Meta+Space"
        context: Qt.ApplicationShortcut
        onActivated: root.spotlightOpen = !root.spotlightOpen
    }
    Shortcut {
        sequence: "Ctrl+Space"
        context: Qt.ApplicationShortcut
        onActivated: root.spotlightOpen = !root.spotlightOpen
    }
    Shortcut {
        sequence: "Ctrl+K"
        context: Qt.ApplicationShortcut
        onActivated: root.spotlightOpen = !root.spotlightOpen
    }
    // macOS Tahoe-style browse mode hotkeys. Ctrl variants are retained for Linux keyboards.
    Shortcut { sequence: "Meta+1"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("applications") }
    Shortcut { sequence: "Meta+2"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("files") }
    Shortcut { sequence: "Meta+3"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("actions") }
    Shortcut { sequence: "Meta+4"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("clipboard") }
    Shortcut { sequence: "Ctrl+1"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("applications") }
    Shortcut { sequence: "Ctrl+2"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("files") }
    Shortcut { sequence: "Ctrl+3"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("actions") }
    Shortcut { sequence: "Ctrl+4"; context: Qt.ApplicationShortcut; enabled: root.spotlightOpen; onActivated: spotlight.openMode("clipboard") }
    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: {
            root.spotlightOpen = false
            root.controlCenterOpen = false
            root.promptOpen = false
        }
    }

    Timer {
        interval: 1500
        running: previewOpenWindows || previewOpenCc || previewOpenSpotlight
        repeat: false
        onTriggered: {
            if (previewOpenCc) {
                root.controlCenterOpen = true
            }
            if (previewOpenSpotlight) {
                root.spotlightOpen = true
            }
            if (previewOpenWindows) {
                root.launchApp("about")
                if (root.openWindows.length >= 1) {
                    const about = root.openWindows[0]
                    about.x = windowLayer.width - about.width - 20
                    about.y = 14
                    root.activateAppWindow(about)
                    root.activeTitle = "Files"
                }
            }
        }
    }

    Component { id: appWindowComponent; AppWindow {} }
    Component { id: privacyPage; PrivacyCenterPage {} }
    Component { id: filesPage; FilesPage {} }
    Component { id: appsPage; AppsPage {} }
    Component { id: notesPage; NotesPage {} }
    Component { id: photosPage; PhotosPage {} }
    Component { id: musicPage; MusicPage {} }
    Component { id: terminalPage; TerminalPage {} }
    Component { id: settingsPage; SettingsPage {} }
    Component { id: aboutPage; AboutPage {} }
}
