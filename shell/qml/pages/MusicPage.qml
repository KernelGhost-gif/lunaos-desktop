// Interactive Music Player UI — Track Selection, Play/Pause, Animated Progress
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

ColumnLayout {
    id: root
    property var desktop
    property int currentTrack: 0
    property bool playing: false
    property real progress: 0.0
    anchors.fill: parent
    anchors.margins: 22
    spacing: 16

    readonly property var tracks: []

    Timer {
        interval: 250
        running: root.playing
        repeat: true
        onTriggered: {
            if (root.tracks.length === 0) {
                root.playing = false
                root.progress = 0.0
                return
            }
            root.progress += 0.004
            if (root.progress >= 1.0) {
                root.progress = 0
                root.currentTrack = (root.currentTrack + 1) % root.tracks.length
            }
        }
    }

    GlassPanel {
        Layout.fillWidth: true
        Layout.preferredHeight: 162
        panelRadius: 18

        RowLayout {
            anchors.fill: parent
            anchors.margins: 18
            spacing: 18

            AppIcon { width: 120; height: 120; source: "../assets/app-icons/music.svg"; fullArtwork: true }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                Text { text: root.tracks.length > 0 ? root.tracks[root.currentTrack].title : "Not Playing"; color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold }
                Text { text: root.tracks.length > 0 ? root.tracks[root.currentTrack].artist : "No audio files loaded"; color: Theme.textMuted; font.pixelSize: 13 }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6; radius: 3; color: Theme.controlBg
                    Rectangle { height: parent.height; width: parent.width * root.progress; radius: 3; color: Theme.accent }
                }

                RowLayout {
                    spacing: 12
                    Rectangle {
                        width: 34; height: 34; radius: 17; color: Theme.controlBg
                        opacity: root.tracks.length > 0 ? 1.0 : 0.4
                        Text { anchors.centerIn: parent; text: "«"; color: Theme.text; font.pixelSize: 15 }
                        TapHandler {
                            enabled: root.tracks.length > 0
                            onTapped: { root.currentTrack = (root.currentTrack + root.tracks.length - 1) % root.tracks.length; root.progress = 0 }
                        }
                    }
                    Rectangle {
                        width: 44; height: 36; radius: 18; color: Theme.accent
                        opacity: root.tracks.length > 0 ? 1.0 : 0.45
                        Text { anchors.centerIn: parent; text: root.playing ? "❚❚" : "▶"; color: "#FFFFFF"; font.pixelSize: 14 }
                        TapHandler {
                            enabled: root.tracks.length > 0
                            onTapped: root.playing = !root.playing
                        }
                    }
                    Rectangle {
                        width: 34; height: 34; radius: 17; color: Theme.controlBg
                        opacity: root.tracks.length > 0 ? 1.0 : 0.4
                        Text { anchors.centerIn: parent; text: "»"; color: Theme.text; font.pixelSize: 15 }
                        TapHandler {
                            enabled: root.tracks.length > 0
                            onTapped: { root.currentTrack = (root.currentTrack + 1) % root.tracks.length; root.progress = 0 }
                        }
                    }
                }
            }
        }
    }

    GlassPanel {
        Layout.fillWidth: true
        Layout.fillHeight: true
        panelRadius: 16

        Text {
            visible: root.tracks.length === 0
            anchors.centerIn: parent
            text: "No audio files loaded."
            color: Theme.textDim
            font.pixelSize: 13
        }

        Column {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 4

            Repeater {
                model: root.tracks
                delegate: Rectangle {
                    width: parent.width
                    height: 48
                    radius: 10
                    color: root.currentTrack === index ? Theme.accentSoft : "transparent"

                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 14
                        Text { Layout.fillWidth: true; text: modelData.title; color: Theme.text; font.pixelSize: 13; font.weight: root.currentTrack === index ? Font.DemiBold : Font.Normal }
                        Text { text: modelData.artist; color: Theme.textMuted; font.pixelSize: 12 }
                        Text { Layout.leftMargin: 16; text: modelData.length; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 11 }
                    }
                    TapHandler { onTapped: { root.currentTrack = index; root.progress = 0; root.playing = true } }
                }
            }
        }
    }
}
