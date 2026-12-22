// Working Photos Gallery with Lightbox Preview & Set Wallpaper Action
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property var desktop
    property int selectedIndex: -1

    readonly property var gallery: [
        { title: "Misty Pine", src: "../assets/wallpapers/misty-pine.jpg", wallIdx: 0 },
        { title: "Silk Dark", src: "../assets/wallpapers/silk-dark.jpg", wallIdx: 1 },
        { title: "Golden Gate Sunrise", src: "../assets/wallpapers/golden-gate-sunrise.jpg", wallIdx: 2 },
        { title: "Golden Gate Night", src: "../assets/wallpapers/golden-gate-night.jpg", wallIdx: 3 },
        { title: "Golden Gate Dusk", src: "../assets/wallpapers/golden-gate-dusk.jpg", wallIdx: 4 },
        { title: "Golden Gate Day", src: "../assets/wallpapers/golden-gate-day.jpg", wallIdx: 5 },
        { title: "Silk Light", src: "../assets/wallpapers/silk-light.jpg", wallIdx: 6 }
    ]

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        spacing: 14

        Text { text: "Photos"; color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold }

        GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: 14
            rowSpacing: 14

            Repeater {
                model: root.gallery
                delegate: GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 190
                    panelRadius: 16
                    clip: true

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 8

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 11
                            clip: true
                            Image { anchors.fill: parent; source: modelData.src; fillMode: Image.PreserveAspectCrop; smooth: true }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
                            Text { Layout.fillWidth: true; text: modelData.title; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
                            Rectangle {
                                width: 88; height: 24; radius: 12; color: Theme.accentSoft
                                Text { anchors.centerIn: parent; text: "Set Wallpaper"; color: Theme.accent; font.pixelSize: 10; font.weight: Font.DemiBold }
                                TapHandler { onTapped: luna.wallpaperIndex = modelData.wallIdx }
                            }
                        }
                    }
                    TapHandler { onTapped: root.selectedIndex = index }
                }
            }
        }
        Item { Layout.fillHeight: true }
    }

    // Lightbox overlay
    Rectangle {
        anchors.fill: parent
        visible: root.selectedIndex >= 0
        color: "#DD060A14"
        Image {
            anchors.fill: parent
            anchors.margins: 36
            source: root.selectedIndex >= 0 ? root.gallery[root.selectedIndex].src : ""
            fillMode: Image.PreserveAspectFit
            smooth: true
        }
        TapHandler { onTapped: root.selectedIndex = -1 }
    }
}
