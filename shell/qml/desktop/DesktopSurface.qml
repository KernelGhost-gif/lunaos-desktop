// LunaOS Desktop Surface — Left Rail (default) or Bottom Dock + Editorial Widgets + Spotlight
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property var openWindows: []
    property var activeApps: []
    property var externalWindowModel
    property int nextWindowZ: 20
    property string activeTitle: "Desktop"
    property bool spotlightOpen: false
    property bool controlCenterOpen: false
    property bool promptOpen: false

    function appSpec(appId) {
        const specs = {
            "privacy":  { title: "Privacy",      subtitle: "", icon: "../assets/app-icons/privacy.svg",  component: privacyPage,  w: 780, h: 520 },
            "files":    { title: "Files",        subtitle: "", icon: "../assets/app-icons/files.svg",    component: filesPage,    w: 780, h: 500 },
            "apps":     { title: "App Store",    subtitle: "", icon: "../assets/app-icons/apps.svg",     component: appsPage,     w: 840, h: 560 },
            "notes":    { title: "Notes",        subtitle: "", icon: "../assets/app-icons/notes.svg",    component: notesPage,    w: 760, h: 500 },
            "photos":   { title: "Photos",       subtitle: "", icon: "../assets/app-icons/photos.svg",   component: photosPage,   w: 760, h: 480 },
            "music":    { title: "Music",        subtitle: "", icon: "../assets/app-icons/music.svg",    component: musicPage,    w: 680, h: 460 },
            "terminal": { title: "Terminal",     subtitle: "", icon: "../assets/app-icons/terminal.svg", component: terminalPage, w: 720, h: 460 },
            "settings": { title: "Settings",     subtitle: "", icon: "../assets/app-icons/settings.svg", component: settingsPage, w: 800, h: 560 },
            "about":    { title: "About LunaOS", subtitle: "", icon: "../assets/app-icons/about.svg",    component: aboutPage,    w: 260, h: 350 }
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

        const maxW = Math.max(360, windowLayer.width - 28)
        const maxH = Math.max(280, windowLayer.height - 28)
        const w = Math.min(spec.w, maxW)
        const h = Math.min(spec.h, maxH)
        const offset = (openWindows.length % 5) * 26
        const x = Math.max(14, Math.min(windowLayer.width - w - 14, (windowLayer.width - w) / 2 - 20 + offset))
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
        openWindows = openWindows.filter(w => w !== win)
        win.destroy()
        refreshActiveApps()
        if (openWindows.length > 0) activateAppWindow(openWindows[openWindows.length - 1])
        else activeTitle = "Desktop"
    }

    function refreshActiveApps() {
        activeApps = openWindows.map(w => w.appId)
    }

    // Dynamic atmospheric wallpaper
    Wallpaper {
        anchors.fill: parent
        wallpaperIndex: luna.wallpaperIndex
    }

    TapHandler {
        onTapped: {
            root.controlCenterOpen = false
        }
    }

    // Editorial ambient desktop widgets (offset neatly from LeftRail when active)
    DesktopWidgets {
        anchors.fill: parent
        anchors.leftMargin: luna.useLeftRail ? Theme.railWidth : 0
        anchors.topMargin: luna.useLeftRail ? 0 : Theme.menuBarHeight
        anchors.bottomMargin: luna.useLeftRail ? 0 : (bottomDock.dockBarHeight + 24)
        visible: !previewHideWidgets && root.openWindows.length === 0
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        onLaunchApp: function(appId) { root.launchApp(appId) }
        onOpenSpotlight: { root.spotlightOpen = true; root.controlCenterOpen = false }
        onLockRequested: accounts.lockSession()
    }

    // Internal shell windows stage
    Item {
        id: windowLayer
        anchors.fill: parent
        anchors.leftMargin: luna.useLeftRail ? Theme.railWidth : 0
        anchors.topMargin: luna.useLeftRail ? 0 : Theme.menuBarHeight
        anchors.bottomMargin: luna.useLeftRail ? 0 : (bottomDock.dockBarHeight + 26)
    }

    // External sandboxed Wayland client layer
    Item {
        id: externalWaylandLayer
        anchors.fill: windowLayer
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

    // Signature Slim Vertical Left Rail (default layout)
    LeftRail {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        z: 2000
        visible: luna.useLeftRail
        activeTitle: root.activeTitle
        controlCenterOpen: root.controlCenterOpen
        onSpotlightClicked: { root.spotlightOpen = !root.spotlightOpen; root.controlCenterOpen = false }
        onControlCenterClicked: { root.controlCenterOpen = !root.controlCenterOpen; root.spotlightOpen = false }
        onLauncherApp: function(appId) { root.launchApp(appId) }
        onLockClicked: accounts.lockSession()
    }

    // Optional Classic Top MenuBar + Bottom Dock (toggleable in Settings!)
    MenuBar {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        z: 2000
        visible: !luna.useLeftRail
        activeTitle: root.activeTitle
        controlCenterOpen: root.controlCenterOpen
        onSpotlightClicked: { root.spotlightOpen = !root.spotlightOpen; root.controlCenterOpen = false }
        onControlCenterClicked: { root.controlCenterOpen = !root.controlCenterOpen; root.spotlightOpen = false }
        onAboutClicked: root.launchApp("about")
        onMenuLaunch: function(appId) { root.launchApp(appId) }
    }

    Dock {
        id: bottomDock
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        z: 1900
        visible: !luna.useLeftRail
        activeApps: root.activeApps
        onLaunchApp: function(appId) { root.launchApp(appId) }
        onSpotlightRequested: root.spotlightOpen = true
        onLockRequested: accounts.lockSession()
    }

    // Floating Liquid Glass Control Center
    ControlCenter {
        anchors.right: parent.right
        anchors.rightMargin: 18
        anchors.top: parent.top
        anchors.topMargin: luna.useLeftRail ? 18 : Theme.menuBarHeight + 10
        z: 2100
        opened: root.controlCenterOpen
        onOpenSettings: {
            root.controlCenterOpen = false
            root.launchApp("settings")
        }
    }

    // Detached Two-Part Glassy Spotlight Search Bar
    Spotlight {
        opened: root.spotlightOpen
        onClosed: root.spotlightOpen = false
        onLaunchApp: function(appId) { root.launchApp(appId) }
        onLockRequested: accounts.lockSession()
    }

    // Brokered permission sheet
    PermissionDialog {
        opened: root.promptOpen
        onClosed: root.promptOpen = false
    }

    // Application-wide keyboard shortcuts
    Shortcut { sequence: "Ctrl+Space"; context: Qt.ApplicationShortcut; onActivated: { root.spotlightOpen = !root.spotlightOpen; root.controlCenterOpen = false } }
    Shortcut { sequence: "Alt+Space"; context: Qt.ApplicationShortcut; onActivated: { root.spotlightOpen = !root.spotlightOpen; root.controlCenterOpen = false } }
    Shortcut { sequence: "Ctrl+K"; context: Qt.ApplicationShortcut; onActivated: { root.spotlightOpen = !root.spotlightOpen; root.controlCenterOpen = false } }
    Shortcut { sequence: "Ctrl+Alt+L"; context: Qt.ApplicationShortcut; onActivated: accounts.lockSession() }
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; onActivated: { root.spotlightOpen = false; root.controlCenterOpen = false; root.promptOpen = false } }

    Timer {
        interval: 1200
        running: previewOpenWindows || previewOpenCc || previewOpenSpotlight || previewOpenApps
        repeat: false
        onTriggered: {
            if (previewOpenSpotlight) root.spotlightOpen = true
            if (previewOpenCc) root.controlCenterOpen = true
            if (previewOpenApps) root.launchApp("apps")
            if (previewOpenWindows) {
                root.launchApp("settings")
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
