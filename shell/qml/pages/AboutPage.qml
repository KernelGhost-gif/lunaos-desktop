// Compact Floating "About LunaOS" Card (matches sleek vertical reference card)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

ColumnLayout {
    id: root
    property var desktop
    anchors.fill: parent
    anchors.leftMargin: 20
    anchors.rightMargin: 20
    anchors.topMargin: 10
    anchors.bottomMargin: 18
    spacing: 10

    // Minimal clean laptop silhouette illustration
    Item {
        Layout.alignment: Qt.AlignHCenter
        width: 118
        height: 76

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 4
            width: 96
            height: 60
            radius: 7
            color: "#111622"
            border.color: "#6B7280"
            border.width: 2

            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: 3
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#7CC0F9" }
                    GradientStop { position: 1.0; color: "#4D8DD6" }
                }
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 64
            width: 114
            height: 5
            radius: 2
            gradient: Gradient {
                GradientStop { position: 0.0; color: "#CBD5E1" }
                GradientStop { position: 1.0; color: "#64748B" }
            }
        }
    }

    Column {
        Layout.alignment: Qt.AlignHCenter
        spacing: 2
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "LunaOS"
            color: Theme.text
            font.family: Theme.uiFont
            font.pixelSize: 18
            font.weight: Font.Bold
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Desktop · Version 0.1"
            color: Theme.textDim
            font.family: Theme.uiFont
            font.pixelSize: 11
        }
    }

    Item { Layout.preferredHeight: 4 }

    GridLayout {
        Layout.alignment: Qt.AlignHCenter
        columns: 2
        columnSpacing: 10
        rowSpacing: 4

        Text { Layout.alignment: Qt.AlignRight; text: "System"; color: Theme.text; font.pixelSize: 11; font.weight: Font.DemiBold }
        Text { text: appCompat.osName; color: Theme.textMuted; font.pixelSize: 11 }

        Text { Layout.alignment: Qt.AlignRight; text: "Kernel"; color: Theme.text; font.pixelSize: 11; font.weight: Font.DemiBold }
        Text { text: appCompat.kernelVersion; color: Theme.textMuted; font.pixelSize: 11 }

        Text { Layout.alignment: Qt.AlignRight; text: "Arch"; color: Theme.text; font.pixelSize: 11; font.weight: Font.DemiBold }
        Text { text: appCompat.cpuArch; color: Theme.textMuted; font.pixelSize: 11 }

        Text { Layout.alignment: Qt.AlignRight; text: "Display"; color: Theme.text; font.pixelSize: 11; font.weight: Font.DemiBold }
        Text { text: "Wayland · Qt 6"; color: Theme.textMuted; font.pixelSize: 11 }
    }

    Item { Layout.fillHeight: true }

    Rectangle {
        Layout.alignment: Qt.AlignHCenter
        width: 96
        height: 26
        radius: 13
        color: infoHover.hovered ? Theme.controlBgHover : Theme.controlBg
        border.color: Theme.border
        border.width: 1
        Text { anchors.centerIn: parent; text: "More Info…"; color: Theme.text; font.pixelSize: 11; font.weight: Font.Medium }
        HoverHandler { id: infoHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { if (root.desktop) root.desktop.launchApp("settings") } }
    }
}
