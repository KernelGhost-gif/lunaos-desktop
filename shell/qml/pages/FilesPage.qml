// Real Working Files Browser (wired to C++ FilesService)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

RowLayout {
    id: root
    property var desktop
    property string activePlace: "Home"
    anchors.fill: parent
    anchors.margins: 10
    spacing: 10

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
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; spacing: 9
                        AppIcon { width: 18; height: 18; source: "../assets/app-icons/files.svg"; fullArtwork: true }
                        Text { text: modelData; color: Theme.text; font.pixelSize: 13; font.weight: root.activePlace === modelData ? Font.DemiBold : Font.Normal }
                    }
                    HoverHandler { id: pHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: { root.activePlace = modelData; filesService.openPlace(modelData) } }
                }
            }

            Item { Layout.fillHeight: true }
        }
    }

    // Real directory view
    ColumnLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                width: 30; height: 30; radius: 15
                color: filesService.canGoUp ? Theme.controlBg : "transparent"
                opacity: filesService.canGoUp ? 1 : 0.35
                Text { anchors.centerIn: parent; text: "‹"; color: Theme.text; font.pixelSize: 18 }
                TapHandler { onTapped: filesService.goUp() }
            }

            Text {
                text: filesService.currentName
                color: Theme.text
                font.pixelSize: 19
                font.weight: Font.Bold
                Layout.fillWidth: true
            }

            Rectangle {
                width: 190; height: 30; radius: 15
                color: Theme.controlBg
                border.color: Theme.border
                TextInput {
                    anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.text; font.pixelSize: 12
                    onTextChanged: filesService.setFilter(text)
                    Text { anchors.verticalCenter: parent.verticalCenter; text: "Search files"; color: Theme.textDim; font.pixelSize: 12; visible: parent.text.length === 0 }
                }
            }
        }

        GlassPanel {
            Layout.fillWidth: true
            Layout.fillHeight: true
            panelRadius: 16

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
                model: filesService.entries
                clip: true
                spacing: 2

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 44
                    radius: 10
                    color: fHover.hovered ? Theme.controlBg : "transparent"

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 12; spacing: 11
                        AppIcon {
                            width: 26; height: 26; fullArtwork: true
                            source: modelData.isDir ? "../assets/app-icons/files.svg" : "../assets/app-icons/notes.svg"
                        }
                        Text { Layout.fillWidth: true; elide: Text.ElideRight; text: modelData.name; color: Theme.text; font.pixelSize: 13 }
                        Text { text: modelData.modified; color: Theme.textDim; font.pixelSize: 11 }
                        Text { Layout.preferredWidth: 64; horizontalAlignment: Text.AlignRight; text: modelData.size; color: Theme.textMuted; font.pixelSize: 11 }
                    }
                    HoverHandler { id: fHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onDoubleTapped: {
                            if (modelData.isDir && modelData.path.length > 0) filesService.openPath(modelData.path)
                            else if (modelData.path.length > 0) filesService.openFile(modelData.path)
                        }
                    }
                }
            }
        }
    }
}
