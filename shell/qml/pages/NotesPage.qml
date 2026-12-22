// Working Notes App — create, edit, select, and delete notes
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

RowLayout {
    id: root
    property var desktop
    property int currentIndex: 0
    anchors.fill: parent
    anchors.margins: 10
    spacing: 10

    ListModel {
        id: notesModel
        ListElement { title: "Untitled Note"; body: "" }
    }

    Rectangle {
        Layout.preferredWidth: 210
        Layout.fillHeight: true
        radius: 16
        color: Theme.sidebarBg
        border.color: Theme.border
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                Text { text: "Notes"; color: Theme.text; font.pixelSize: 15; font.weight: Font.Bold; Layout.fillWidth: true; leftPadding: 6 }
                Rectangle {
                    width: 26; height: 26; radius: 13; color: Theme.accent
                    Text { anchors.centerIn: parent; text: "+"; color: "#FFFFFF"; font.pixelSize: 16; font.weight: Font.Bold }
                    TapHandler {
                        onTapped: {
                            notesModel.insert(0, { title: "Untitled Note", body: "" })
                            root.currentIndex = 0
                        }
                    }
                }
            }

            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                model: notesModel
                clip: true
                spacing: 4

                delegate: Rectangle {
                    width: ListView.view.width
                    height: 54
                    radius: 10
                    color: root.currentIndex === index ? Theme.accentSoft : (nHover.hovered ? Theme.controlBg : "transparent")
                    Column {
                        anchors.fill: parent; anchors.margins: 9; spacing: 2
                        Text { width: parent.width; elide: Text.ElideRight; text: model.title; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                        Text { width: parent.width; elide: Text.ElideRight; text: model.body.replace(/\n/g, " "); color: Theme.textMuted; font.pixelSize: 11 }
                    }
                    HoverHandler { id: nHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: root.currentIndex = index }
                }
            }
        }
    }

    GlassPanel {
        Layout.fillWidth: true
        Layout.fillHeight: true
        panelRadius: 16

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                    TextInput {
                        Layout.fillWidth: true
                        text: notesModel.count > 0 ? notesModel.get(root.currentIndex).title : ""
                        font.family: Theme.uiFont
                        font.pixelSize: 20
                        font.weight: Font.Bold
                        color: Theme.text
                        onTextEdited: if (notesModel.count > 0) notesModel.setProperty(root.currentIndex, "title", text)
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Note title"; color: Theme.textDim; font: parent.font; visible: parent.text.length === 0 }
                    }
                Rectangle {
                    visible: notesModel.count > 1
                    width: 64; height: 26; radius: 13; color: Theme.controlBg
                    Text { anchors.centerIn: parent; text: "Delete"; color: Theme.danger; font.pixelSize: 11; font.weight: Font.Medium }
                    TapHandler {
                        onTapped: {
                            notesModel.remove(root.currentIndex)
                            root.currentIndex = Math.max(0, Math.min(root.currentIndex, notesModel.count - 1))
                        }
                    }
                }
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: Theme.border }

            TextArea {
                Layout.fillWidth: true
                Layout.fillHeight: true
                wrapMode: TextEdit.Wrap
                placeholderText: "Start typing…"
                placeholderTextColor: Theme.textDim
                text: notesModel.count > 0 ? notesModel.get(root.currentIndex).body : ""
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 14
                background: Item {}
                onTextChanged: if (notesModel.count > 0) notesModel.setProperty(root.currentIndex, "body", text)
            }
        }
    }
}
