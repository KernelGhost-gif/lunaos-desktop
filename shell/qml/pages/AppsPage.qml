// LunaOS App Store & Compatibility Center
// Real XDG .desktop apps, live Flathub API v2 catalog, Flatpak CLI, apt-cache search,
// and Bubblewrap-sandboxed AppImage launcher — zero fake listings or mock ratings.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

RowLayout {
    id: root
    property var desktop
    property string section: "discover"
    property string installedFilter: ""
    property bool logExpanded: false

    anchors.fill: parent
    anchors.margins: 10
    spacing: 10

    function filteredInstalled() {
        const q = installedFilter.trim().toLowerCase()
        if (q.length === 0) return appStore.installedApps
        return appStore.installedApps.filter(a =>
            a.name.toLowerCase().indexOf(q) >= 0
            || a.comment.toLowerCase().indexOf(q) >= 0
            || a.source.toLowerCase().indexOf(q) >= 0
        )
    }

    // Detached floating frosted sidebar (matches Files, Privacy & Settings)
    Rectangle {
        Layout.preferredWidth: 192
        Layout.fillHeight: true
        radius: 16
        color: Theme.sidebarBg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 4

            Text {
                text: "APP STORE"
                color: Theme.textDim
                font.family: Theme.monoFont
                font.pixelSize: 10
                font.weight: Font.Bold
                leftPadding: 10
                bottomPadding: 4
            }

            Repeater {
                model: [
                    { id: "discover",  label: "Discover",       icon: "spotlight-applications" },
                    { id: "installed", label: "Installed",      icon: "folder" },
                    { id: "runtimes",  label: "Runtimes & APT", icon: "terminal" }
                ]
                delegate: Rectangle {
                    Layout.fillWidth: true
                    height: 36
                    radius: 10
                    color: root.section === modelData.id ? Theme.accentSoft : (navHov.hovered ? Theme.controlBg : "transparent")
                    border.color: root.section === modelData.id ? Theme.accentBorder : "transparent"
                    border.width: 1
                    Behavior on color { ColorAnimation { duration: Theme.motionFast } }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10
                        Image {
                            width: 14; height: 14
                            source: "image://lunaos-icons/" + modelData.icon
                            smooth: true
                            opacity: root.section === modelData.id ? 1.0 : 0.78
                        }
                        Text {
                            Layout.fillWidth: true
                            text: modelData.label
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            font.weight: root.section === modelData.id ? Font.DemiBold : Font.Normal
                        }
                        Text {
                            visible: modelData.id === "installed"
                            text: appStore.installedApps.length
                            color: Theme.textDim
                            font.family: Theme.monoFont
                            font.pixelSize: 10
                        }
                    }
                    HoverHandler { id: navHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.section = modelData.id }
                }
            }

            Item { Layout.fillHeight: true }

            // Honest runtime capability summary
            Rectangle {
                Layout.fillWidth: true
                height: capCol.implicitHeight + 16
                radius: 12
                color: Theme.withAlpha(Theme.desktopBg, 0.28)
                border.color: Theme.border
                border.width: 1

                Column {
                    id: capCol
                    anchors.fill: parent
                    anchors.margins: 8
                    spacing: 4
                    Text { text: "BACKENDS"; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 9; font.weight: Font.Bold }
                    Text { text: "Flatpak · " + (appStore.flatpakAvailable ? "Ready" : "Missing"); color: appStore.flatpakAvailable ? Theme.ok : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 10 }
                    Text { text: "APT index · " + (appStore.aptAvailable ? "Ready" : "Missing"); color: appStore.aptAvailable ? Theme.ok : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 10 }
                    Text { text: "Bubblewrap · " + (appStore.bwrapAvailable ? "Ready" : "Missing"); color: appStore.bwrapAvailable ? Theme.ok : Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 10 }
                }
            }
        }
    }

    // Main content column
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        // Header bar
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: root.section === "discover" ? "Discover"
                         : root.section === "installed" ? "Installed Apps"
                         : "Runtimes & APT"
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 21
                    font.weight: Font.Bold
                }
                Text {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: root.section === "discover" ? appStore.storeStatus
                         : root.section === "installed" ? (appStore.lastLaunchMessage.length > 0 ? appStore.lastLaunchMessage : (appStore.installedApps.length + " XDG desktop app(s) found on this machine"))
                         : "Flatpak, Ubuntu/Debian APT containers, and sandboxed AppImages"
                    color: root.section === "discover" && appStore.hasNetworkError ? Theme.warn : Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                }
            }

            // Refresh / Update controls
            Rectangle {
                visible: root.section === "discover"
                height: 30; radius: 15
                width: updTxt.implicitWidth + 24
                color: Theme.controlBg
                border.color: Theme.border
                border.width: 1
                opacity: appStore.flatpakAvailable && !appStore.busy ? 1.0 : 0.45
                Text { id: updTxt; anchors.centerIn: parent; text: "Update All"; color: Theme.text; font.pixelSize: 11; font.weight: Font.Medium }
                HoverHandler { cursorShape: appStore.flatpakAvailable && !appStore.busy ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler {
                    enabled: appStore.flatpakAvailable && !appStore.busy
                    onTapped: { root.logExpanded = true; appStore.updateFlatpak() }
                }
            }

            Rectangle {
                visible: root.section === "discover" || root.section === "installed"
                height: 30; radius: 15
                width: refTxt.implicitWidth + 22
                color: Theme.controlBg
                border.color: Theme.border
                border.width: 1
                Text { id: refTxt; anchors.centerIn: parent; text: "Refresh"; color: Theme.text; font.pixelSize: 11; font.weight: Font.Medium }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        if (root.section === "discover") appStore.searchStore(storeSearchInput.text)
                        else appStore.refreshInstalled()
                    }
                }
            }
        }

        // TAB 1: DISCOVER (Live Flathub API v2)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.section === "discover"
            spacing: 10

            // Flathub search bar
            Rectangle {
                Layout.fillWidth: true
                height: 38
                radius: 19
                color: Theme.controlBg
                border.color: Theme.accentBorder
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 6
                    spacing: 8

                    Image { width: 14; height: 14; source: "image://lunaos-icons/search"; smooth: true; opacity: 0.7 }

                    TextInput {
                        id: storeSearchInput
                        Layout.fillWidth: true
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        clip: true
                        onAccepted: appStore.searchStore(text)
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Search Flathub catalog (press Enter)…"
                            color: Theme.textDim
                            font.pixelSize: 13
                            visible: parent.text.length === 0
                        }
                    }

                    Rectangle {
                        height: 28; radius: 14
                        width: goTxt.implicitWidth + 20
                        color: Theme.accent
                        Text { id: goTxt; anchors.centerIn: parent; text: "Search"; color: "#0B1211"; font.pixelSize: 11; font.weight: Font.Bold }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: appStore.searchStore(storeSearchInput.text) }
                    }
                }
            }

            // Live catalog grid or honest loading/offline/empty state
            GlassPanel {
                Layout.fillWidth: true
                Layout.fillHeight: true
                panelRadius: 16
                clip: true

                Column {
                    anchors.centerIn: parent
                    spacing: 10
                    width: Math.min(380, parent.width - 40)
                    visible: appStore.storeLoading || appStore.storeApps.length === 0

                    Text {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: appStore.storeLoading ? "Loading live catalog from Flathub…"
                             : appStore.hasNetworkError ? appStore.storeStatus
                             : appStore.storeStatus
                        color: appStore.hasNetworkError ? Theme.warn : Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                    }

                    Rectangle {
                        visible: !appStore.storeLoading && appStore.hasNetworkError
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 88; height: 30; radius: 15
                        color: Theme.accentSoft
                        border.color: Theme.accentBorder
                        border.width: 1
                        Text { anchors.centerIn: parent; text: "Retry"; color: Theme.accentHero; font.pixelSize: 12; font.weight: Font.DemiBold }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: appStore.searchStore(storeSearchInput.text) }
                    }
                }

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 10
                    visible: !appStore.storeLoading && appStore.storeApps.length > 0
                    contentHeight: storeGrid.implicitHeight + 8
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

                    GridLayout {
                        id: storeGrid
                        width: parent.width - 4
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 10

                        Repeater {
                            model: appStore.storeApps
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 84
                                radius: 14
                                color: Theme.withAlpha(Theme.desktopBg, 0.28)
                                border.color: Theme.border
                                border.width: 1

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 12
                                    spacing: 11

                                    // Real Flathub icon with crisp monogram fallback
                                    Rectangle {
                                        width: 46; height: 46; radius: 12
                                        color: Theme.accentSoft
                                        border.color: Theme.accentBorder
                                        border.width: 1
                                        clip: true

                                        Text {
                                            anchors.centerIn: parent
                                            visible: remoteIcon.status !== Image.Ready
                                            text: modelData.name.slice(0, 1).toUpperCase()
                                            color: Theme.accentHero
                                            font.family: Theme.uiFont
                                            font.pixelSize: 18
                                            font.weight: Font.Bold
                                        }

                                        Image {
                                            id: remoteIcon
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            source: modelData.icon.length > 0 ? modelData.icon : ""
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            smooth: true
                                        }
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            Text {
                                                Layout.maximumWidth: 150
                                                elide: Text.ElideRight
                                                text: modelData.name
                                                color: Theme.text
                                                font.family: Theme.uiFont
                                                font.pixelSize: 13
                                                font.weight: Font.DemiBold
                                            }
                                            Rectangle {
                                                visible: modelData.verified === true
                                                width: 7; height: 7; radius: 4
                                                color: Theme.ok
                                            }
                                            Item { Layout.fillWidth: true }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.summary.length > 0 ? modelData.summary : modelData.appId
                                            color: Theme.textMuted
                                            font.family: Theme.uiFont
                                            font.pixelSize: 11
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: modelData.developer.length > 0 ? modelData.developer : modelData.appId
                                            color: Theme.textDim
                                            font.family: Theme.monoFont
                                            font.pixelSize: 10
                                        }
                                    }

                                    Rectangle {
                                        width: 68; height: 28; radius: 14
                                        color: modelData.installed ? Theme.controlBg : Theme.accent
                                        border.color: modelData.installed ? Theme.border : "transparent"
                                        border.width: 1
                                        opacity: appStore.busy ? 0.5 : 1.0
                                        Text {
                                            anchors.centerIn: parent
                                            text: modelData.installed ? "Remove" : "Install"
                                            color: modelData.installed ? Theme.danger : "#0B1211"
                                            font.family: Theme.uiFont
                                            font.pixelSize: 11
                                            font.weight: Font.DemiBold
                                        }
                                        HoverHandler { cursorShape: appStore.busy ? Qt.ArrowCursor : Qt.PointingHandCursor }
                                        TapHandler {
                                            enabled: !appStore.busy
                                            onTapped: {
                                                root.logExpanded = true
                                                if (modelData.installed) appStore.uninstallFlatpak(modelData.appId)
                                                else appStore.installFlatpak(modelData.appId)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // TAB 2: INSTALLED (Real XDG .desktop apps)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.section === "installed"
            spacing: 10

            Rectangle {
                Layout.fillWidth: true
                height: 36; radius: 18
                color: Theme.controlBg
                border.color: Theme.border
                border.width: 1
                RowLayout {
                    anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14; spacing: 8
                    Image { width: 13; height: 13; source: "image://lunaos-icons/search"; smooth: true; opacity: 0.7 }
                    TextInput {
                        Layout.fillWidth: true
                        color: Theme.text; font.pixelSize: 12
                        onTextChanged: root.installedFilter = text
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Filter installed applications…"; color: Theme.textDim; font.pixelSize: 12; visible: parent.text.length === 0 }
                    }
                }
            }

            GlassPanel {
                Layout.fillWidth: true
                Layout.fillHeight: true
                panelRadius: 16
                clip: true

                readonly property var rows: root.filteredInstalled()

                Text {
                    visible: parent.rows.length === 0
                    anchors.centerIn: parent
                    text: appStore.installedApps.length === 0
                        ? "No .desktop applications found in XDG directories."
                        : "No installed apps match your filter."
                    color: Theme.textDim
                    font.pixelSize: 12
                }

                ListView {
                    anchors.fill: parent
                    anchors.margins: 8
                    visible: parent.rows.length > 0
                    model: parent.rows
                    clip: true
                    spacing: 4

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 54
                        radius: 11
                        color: instHov.hovered ? Theme.controlBg : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 12
                            spacing: 11

                            Rectangle {
                                width: 34; height: 34; radius: 9
                                color: Theme.accentSoft
                                border.color: Theme.accentBorder
                                border.width: 1
                                Text {
                                    anchors.centerIn: parent
                                    visible: localIcon.status !== Image.Ready
                                    text: modelData.name.slice(0, 1).toUpperCase()
                                    color: Theme.accentHero
                                    font.pixelSize: 14
                                    font.weight: Font.Bold
                                }
                                Image {
                                    id: localIcon
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    source: modelData.iconPath.length > 0 ? modelData.iconPath : ""
                                    fillMode: Image.PreserveAspectFit
                                    smooth: true
                                }
                            }

                            Column {
                                Layout.fillWidth: true
                                spacing: 1
                                Text { width: parent.width; elide: Text.ElideRight; text: modelData.name; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                Text { width: parent.width; elide: Text.ElideRight; text: modelData.comment.length > 0 ? modelData.comment : modelData.appId; color: Theme.textMuted; font.pixelSize: 11 }
                            }

                            StatusPill {
                                text: modelData.source
                                tone: modelData.source === "Flatpak" ? "accent" : "neutral"
                            }

                            Rectangle {
                                width: 64; height: 26; radius: 13
                                color: Theme.accentSoft
                                border.color: Theme.accentBorder
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "Launch"; color: Theme.accentHero; font.pixelSize: 11; font.weight: Font.DemiBold }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: appStore.launchDesktopApp(modelData.desktopPath) }
                            }
                        }

                        HoverHandler { id: instHov }
                    }
                }
            }
        }

        // TAB 3: RUNTIMES, UBUNTU/DEBIAN APT & APPIMAGE SANDBOX
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.section === "runtimes"
            contentHeight: rtColAll.implicitHeight + 12
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: rtColAll
                width: parent.width - 4
                spacing: 12

                // Ubuntu / Debian APT index search
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: aptCol.implicitHeight + 24
                    panelRadius: 16

                    ColumnLayout {
                        id: aptCol
                        anchors.fill: parent
                        anchors.margins: 12
                        spacing: 8

                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "Ubuntu / Debian Repository Search (apt-cache)"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            StatusPill { text: appStore.aptAvailable ? "Ready" : "Unavailable"; tone: appStore.aptAvailable ? "ok" : "neutral" }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Rectangle {
                                Layout.fillWidth: true; height: 34; radius: 17
                                color: Theme.controlBg; border.color: Theme.border; border.width: 1
                                TextInput {
                                    id: aptInput
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text; font.pixelSize: 12
                                    onAccepted: appStore.searchApt(text)
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Search deb package (e.g. ripgrep, vlc, gimp)…"; color: Theme.textDim; font.pixelSize: 12; visible: parent.text.length === 0 }
                                }
                            }
                            Rectangle {
                                width: 68; height: 34; radius: 17
                                color: appStore.aptAvailable ? Theme.accent : Theme.controlBg
                                Text { anchors.centerIn: parent; text: appStore.aptSearching ? "…" : "Search"; color: appStore.aptAvailable ? "#0B1211" : Theme.textDim; font.pixelSize: 11; font.weight: Font.Bold }
                                HoverHandler { cursorShape: appStore.aptAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor }
                                TapHandler { enabled: appStore.aptAvailable; onTapped: appStore.searchApt(aptInput.text) }
                            }
                        }

                        Text { text: appStore.aptStatus; color: Theme.textMuted; font.pixelSize: 11 }

                        Repeater {
                            model: Math.min(8, appStore.aptResults.length)
                            delegate: Rectangle {
                                Layout.fillWidth: true
                                height: 48
                                radius: 10
                                color: Theme.withAlpha(Theme.desktopBg, 0.24)
                                readonly property var pkg: appStore.aptResults[index]
                                RowLayout {
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10; spacing: 8
                                    Column {
                                        Layout.fillWidth: true
                                        Text { width: parent.width; elide: Text.ElideRight; text: pkg.name; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        Text { width: parent.width; elide: Text.ElideRight; text: pkg.summary; color: Theme.textMuted; font.pixelSize: 11 }
                                    }
                                    Text { text: "via luna-pkg"; color: Theme.accentHero; font.family: Theme.monoFont; font.pixelSize: 10 }
                                }
                            }
                        }
                    }
                }

                // Sandboxed AppImage launcher (fail-closed without bwrap)
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: aiCol.implicitHeight + 24
                    panelRadius: 16

                    ColumnLayout {
                        id: aiCol
                        anchors.fill: parent; anchors.margins: 12; spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; text: "AppImage Sandbox Launcher (Bubblewrap)"; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            StatusPill { text: appStore.bwrapAvailable ? "bwrap ready" : "bwrap missing"; tone: appStore.bwrapAvailable ? "ok" : "neutral" }
                        }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 8
                            Rectangle {
                                Layout.fillWidth: true; height: 34; radius: 17
                                color: Theme.controlBg; border.color: Theme.border; border.width: 1
                                TextInput {
                                    id: appImageInput
                                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                                    verticalAlignment: TextInput.AlignVCenter
                                    color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 11
                                    Text { anchors.verticalCenter: parent.verticalCenter; text: "/path/to/MyApp.AppImage"; color: Theme.textDim; font.pixelSize: 11; visible: parent.text.length === 0 }
                                }
                            }
                            Rectangle {
                                width: 78; height: 34; radius: 17
                                color: appStore.bwrapAvailable ? Theme.accentSoft : Theme.controlBg
                                border.color: appStore.bwrapAvailable ? Theme.accentBorder : Theme.border
                                border.width: 1
                                Text { anchors.centerIn: parent; text: "Launch"; color: appStore.bwrapAvailable ? Theme.accentHero : Theme.textDim; font.pixelSize: 11; font.weight: Font.DemiBold }
                                HoverHandler { cursorShape: appStore.bwrapAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor }
                                TapHandler { enabled: appStore.bwrapAvailable; onTapped: appStore.launchAppImage(appImageInput.text) }
                            }
                        }
                        Text {
                            visible: appStore.lastLaunchMessage.length > 0
                            Layout.fillWidth: true; wrapMode: Text.WordWrap
                            text: appStore.lastLaunchMessage
                            color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 10
                        }
                    }
                }

                // Live detected runtimes list
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: rtInner.implicitHeight
                    panelRadius: 16

                    Column {
                        id: rtInner
                        anchors.left: parent.left; anchors.right: parent.right
                        Repeater {
                            model: appCompat.runtimes
                            delegate: Item {
                                width: rtInner.width; height: 54
                                Column {
                                    anchors.left: parent.left; anchors.leftMargin: 14
                                    anchors.right: rtPill.left; anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Text { text: modelData.name; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.desc; color: Theme.textMuted; font.pixelSize: 11 }
                                }
                                StatusPill {
                                    id: rtPill
                                    anchors.right: parent.right; anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.available ? "Ready" : "Missing"
                                    tone: modelData.available ? "ok" : "neutral"
                                }
                            }
                        }
                    }
                }
            }
        }

        // Collapsible streaming package operation log
        Rectangle {
            Layout.fillWidth: true
            visible: appStore.busy || appStore.operationLog.length > 0
            Layout.preferredHeight: root.logExpanded ? 116 : 32
            radius: 12
            color: Theme.withAlpha(Theme.desktopBg, 0.56)
            border.color: appStore.busy ? Theme.accentBorder : Theme.border
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true
                        text: appStore.busy ? appStore.busyLabel : "Package Log"
                        color: appStore.busy ? Theme.accentHero : Theme.textMuted
                        font.family: Theme.monoFont
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        TapHandler { onTapped: root.logExpanded = !root.logExpanded }
                    }
                    Text {
                        visible: appStore.busy
                        text: "Cancel"
                        color: Theme.danger
                        font.family: Theme.monoFont
                        font.pixelSize: 10
                        TapHandler { onTapped: appStore.cancelOperation() }
                    }
                    Text {
                        visible: !appStore.busy
                        text: "Clear"
                        color: Theme.textDim
                        font.family: Theme.monoFont
                        font.pixelSize: 10
                        TapHandler { onTapped: { appStore.clearLog(); root.logExpanded = false } }
                    }
                }

                Flickable {
                    visible: root.logExpanded
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: logText.implicitHeight
                    clip: true
                    Text {
                        id: logText
                        width: parent.width
                        wrapMode: Text.WrapAnywhere
                        text: appStore.operationLog
                        color: Theme.textMuted
                        font.family: Theme.monoFont
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
