// Real Working Files Browser (wired to C++ FilesService with folder navigation, creation & Quick Look preview)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

RowLayout {
    id: root
    property var desktop
    property string activePlace: "Home"
    property int selectedIndex: -1
    property bool creatingFolder: false

    anchors.fill: parent
    anchors.margins: 10
    spacing: 10

    function selectedItem() {
        if (selectedIndex >= 0 && selectedIndex < filesService.entries.length) {
            return filesService.entries[selectedIndex]
        }
        return null
    }

    // Detached floating glass sidebar
    Rectangle {
        Layout.preferredWidth: 184
        Layout.fillHeight: true
        radius: 16
        color: Theme.sidebarBg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 3

            Text { text: "Favorites"; color: Theme.textDim; font.pixelSize: 11; font.weight: Font.DemiBold; leftPadding: 10; bottomPadding: 4 }

            Repeater {
                model: ["Home", "Desktop", "Documents", "Downloads", "Pictures"]
                delegate: Rectangle {
                    Layout.fillWidth: true
                    height: 32
                    radius: 9
                    color: root.activePlace === modelData ? Theme.accentSoft : (pHover.hovered ? Theme.controlBg : "transparent")
                    border.color: root.activePlace === modelData ? Theme.accentBorder : "transparent"
                    border.width: 1
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; spacing: 9
                        AppIcon { width: 18; height: 18; source: "../assets/app-icons/files.svg"; fullArtwork: true }
                        Text { Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter | Qt.AlignLeft; verticalAlignment: Text.AlignVCenter; text: modelData; color: Theme.text; font.pixelSize: 13; font.weight: root.activePlace === modelData ? Font.DemiBold : Font.Normal }
                    }
                    HoverHandler { id: pHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            root.activePlace = modelData
                            root.selectedIndex = -1
                            filesService.openPlace(modelData)
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true }

            // Show hidden files toggle
            Rectangle {
                Layout.fillWidth: true
                height: 30
                radius: 9
                color: filesService.showHidden ? Theme.accentSoft : (hidHov.hovered ? Theme.controlBg : "transparent")
                Text {
                    anchors.centerIn: parent
                    text: filesService.showHidden ? "Hide .dotfiles" : "Show .dotfiles"
                    color: filesService.showHidden ? Theme.accentHero : Theme.textDim
                    font.pixelSize: 11
                }
                HoverHandler { id: hidHov; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: { root.selectedIndex = -1; filesService.showHidden = !filesService.showHidden } }
            }
        }
    }

    // Real directory view
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                width: 30; height: 30; radius: 15
                color: filesService.canGoUp ? Theme.controlBg : "transparent"
                border.color: filesService.canGoUp ? Theme.border : "transparent"
                border.width: 1
                opacity: filesService.canGoUp ? 1 : 0.35
                Text { anchors.centerIn: parent; text: "‹"; color: Theme.text; font.pixelSize: 18 }
                HoverHandler { cursorShape: filesService.canGoUp ? Qt.PointingHandCursor : Qt.ArrowCursor }
                TapHandler { enabled: filesService.canGoUp; onTapped: { root.selectedIndex = -1; filesService.goUp() } }
            }

            Column {
                Layout.fillWidth: true
                spacing: 0
                Text {
                    width: parent.width; elide: Text.ElideRight
                    text: filesService.currentName
                    color: Theme.text; font.pixelSize: 18; font.weight: Font.Bold
                }
                Text {
                    width: parent.width; elide: Text.ElideMiddle
                    text: filesService.currentPath
                    color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 10
                }
            }

            Rectangle {
                height: 28; radius: 14
                width: nfTxt.implicitWidth + 18
                color: Theme.controlBg
                border.color: Theme.border; border.width: 1
                Text { id: nfTxt; anchors.centerIn: parent; text: "+ Folder"; color: Theme.text; font.pixelSize: 11 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    onTapped: {
                        root.creatingFolder = !root.creatingFolder
                        if (root.creatingFolder) Qt.callLater(() => newFolderInput.forceActiveFocus())
                    }
                }
            }

            Rectangle {
                height: 28; radius: 14
                width: rfTxt.implicitWidth + 18
                color: Theme.controlBg
                border.color: Theme.border; border.width: 1
                Text { id: rfTxt; anchors.centerIn: parent; text: "Refresh"; color: Theme.text; font.pixelSize: 11 }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: filesService.refresh() }
            }

            Rectangle {
                width: 168; height: 28; radius: 14
                color: Theme.controlBg
                border.color: Theme.border; border.width: 1
                TextInput {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.pixelSize: 12
                    onTextChanged: { root.selectedIndex = -1; filesService.setFilter(text) }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Filter…"; color: Theme.textDim; font.pixelSize: 12; visible: parent.text.length === 0 }
                }
            }
        }

        // Inline New Folder prompt bar
        Rectangle {
            visible: root.creatingFolder
            Layout.fillWidth: true
            height: 36
            radius: 12
            color: Theme.controlBg
            border.color: Theme.accentBorder
            border.width: 1
            RowLayout {
                anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 6; spacing: 8
                TextInput {
                    id: newFolderInput
                    Layout.fillWidth: true
                    color: Theme.text; font.pixelSize: 12
                    onAccepted: {
                        if (filesService.createFolder(text)) {
                            text = ""
                            root.creatingFolder = false
                        }
                    }
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "New folder name (Enter to create)…"; color: Theme.textDim; font.pixelSize: 12; visible: parent.text.length === 0 }
                }
                Rectangle {
                    width: 60; height: 24; radius: 12; color: Theme.accent
                    Text { anchors.centerIn: parent; text: "Create"; color: "#0B1211"; font.pixelSize: 11; font.weight: Font.Bold }
                    TapHandler {
                        onTapped: {
                            if (filesService.createFolder(newFolderInput.text)) {
                                newFolderInput.text = ""
                                root.creatingFolder = false
                            }
                        }
                    }
                }
            }
        }

        // Directory listing OR inline Quick Look preview
        GlassPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            panelRadius: 16
            clip: true

            // Inline Quick Look Preview (image or text file)
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                visible: filesService.hasPreview
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        Layout.fillWidth: true; elide: Text.ElideRight
                        text: filesService.previewTitle
                        color: Theme.text; font.pixelSize: 14; font.weight: Font.Bold
                    }
                    Rectangle {
                        width: 58; height: 26; radius: 13
                        color: Theme.controlBg; border.color: Theme.border; border.width: 1
                        Text { anchors.centerIn: parent; text: "Close"; color: Theme.text; font.pixelSize: 11 }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: filesService.closePreview() }
                    }
                }

                Image {
                    visible: filesService.previewKind === "image"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    source: filesService.previewUrl
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                }

                Flickable {
                    visible: filesService.previewKind === "text"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    contentHeight: prevTxt.implicitHeight + 12
                    clip: true
                    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
                    TextEdit {
                        id: prevTxt
                        width: parent.width
                        readOnly: true
                        selectByMouse: true
                        wrapMode: TextEdit.Wrap
                        text: filesService.previewText
                        color: Theme.text
                        font.family: Theme.monoFont
                        font.pixelSize: 12
                    }
                }
            }

            // Directory entries
            Item {
                anchors.fill: parent
                visible: !filesService.hasPreview

                Text {
                    visible: filesService.entries.length === 0
                    anchors.centerIn: parent
                    text: "Empty folder"
                    color: Theme.textDim
                    font.pixelSize: 13
                }

                ListView {
                    anchors.fill: parent
                    anchors.margins: 8
                    visible: filesService.entries.length > 0
                    model: filesService.entries
                    clip: true
                    spacing: 2

                    delegate: Rectangle {
                        width: ListView.view.width
                        height: 42
                        radius: 10
                        readonly property bool isSel: index === root.selectedIndex
                        color: isSel ? Theme.accentSoft : (rowMouse.containsMouse ? Theme.controlBg : "transparent")
                        border.color: isSel ? Theme.accentBorder : "transparent"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 12; spacing: 11
                            AppIcon {
                                width: 24; height: 24; fullArtwork: true
                                source: modelData.isDir ? "../assets/app-icons/files.svg" : "../assets/app-icons/notes.svg"
                            }
                            Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name; color: Theme.text; font.pixelSize: 13 }
                            Text { text: modelData.modified; color: Theme.textDim; font.pixelSize: 11 }
                            Text { Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight; text: modelData.size; color: Theme.textMuted; font.pixelSize: 11 }
                            Rectangle {
                                visible: isSel || rowMouse.containsMouse
                                width: 52; height: 24; radius: 12
                                color: Theme.accent
                                Text { anchors.centerIn: parent; text: "Open"; color: "#0B1211"; font.pixelSize: 11; font.weight: Font.Bold }
                            }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                // Single click selects, or opens directly if clicking the right-side Open pill.
                                if (mouse.x >= width - 70) {
                                    filesService.openOrPreview(modelData.path)
                                    root.selectedIndex = -1
                                } else {
                                    root.selectedIndex = index
                                }
                            }
                            onDoubleClicked: {
                                filesService.openOrPreview(modelData.path)
                                root.selectedIndex = -1
                            }
                        }
                    }
                }
            }
        }

        // Honest footer status line when an action or error occurs
        Text {
            visible: filesService.statusMessage.length > 0
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: filesService.statusMessage
            color: Theme.textMuted
            font.family: Theme.monoFont
            font.pixelSize: 11
        }
    }
}
