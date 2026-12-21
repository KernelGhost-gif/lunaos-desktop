// macOS Sheet-style Brokered Permission Dialog (luna-portald requirements)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property bool opened: false
    property string selectedScope: "Once"
    signal closed()

    anchors.fill: parent
    visible: opacity > 0.01
    opacity: opened ? 1 : 0
    z: 2600

    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }

    Rectangle {
        anchors.fill: parent
        color: "#55000000"
        TapHandler { onTapped: root.closed() }
    }

    GlassPanel {
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 40)
        height: dialogCol.implicitHeight + 36
        elevated: true
        panelRadius: 20

        ColumnLayout {
            id: dialogCol
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            RowLayout {
                spacing: 14

                AppIcon {
                    width: 48
                    height: 48
                    source: "../assets/icons/camera.svg"
                    backgroundColor: "#0A84FF"
                    secondaryColor: "#1D4ED8"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Text {
                        text: "LUNA-PORTALD · BROKERED REQUEST"
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: Theme.accent
                    }
                    Text {
                        text: "Allow Video Call to access Camera?"
                        font.family: Theme.uiFont
                        font.pixelSize: 16
                        font.weight: Font.Bold
                        color: Theme.text
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }
            }

            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: idGrid.implicitHeight + 20
                panelRadius: 12

                GridLayout {
                    id: idGrid
                    anchors.fill: parent
                    anchors.margins: 10
                    columns: 2
                    columnSpacing: 12
                    rowSpacing: 5

                    Text { text: "App ID"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: "org.lunaos.videocall (microvm)"; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 11 }
                    Text { text: "Publisher"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: "LunaOS Project · ed25519:7c41…a90f ✓"; color: Theme.ok; font.family: Theme.monoFont; font.pixelSize: 11 }
                    Text { text: "Digest"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: "sha256:4a91b82f…88d3c1e7"; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 11 }
                    Text { text: "Scope"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: "PipeWire · Integrated HD Camera only"; color: Theme.text; font.pixelSize: 11 }
                }
            }

            Text {
                Layout.fillWidth: true
                text: "Declared reason: Share live video during an active call. No background capture or microphone access is granted. Broader sandbox changes require a fresh app launch."
                color: Theme.textMuted
                font.pixelSize: 12
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Repeater {
                    model: [
                        { id: "Once", title: "One-time", sub: "Single use" },
                        { id: "ThisSession", title: "This session", sub: "Revocable anytime" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 48
                        radius: 11
                        color: root.selectedScope === modelData.id ? Theme.accentSoft : Theme.controlBg
                        border.color: root.selectedScope === modelData.id ? Theme.accent : Theme.border
                        border.width: 1

                        Column {
                            anchors.centerIn: parent
                            spacing: 1
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.title; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.sub; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                        TapHandler { onTapped: root.selectedScope = modelData.id }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                StatusPill { text: "Revocable immediately"; tone: "ok" }
                Item { Layout.fillWidth: true }

                Rectangle {
                    width: 116
                    height: 34
                    radius: 9
                    color: Theme.accent
                    Text { anchors.centerIn: parent; text: "Deny (Default)"; color: "#FFFFFF"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    TapHandler {
                        onTapped: {
                            broker.recordPromptDecision("org.lunaos.videocall", "Camera (Integrated HD)", root.selectedScope, false)
                            root.closed()
                        }
                    }
                }

                Rectangle {
                    width: 74
                    height: 34
                    radius: 9
                    color: Theme.controlBg
                    border.color: Theme.borderStrong
                    Text { anchors.centerIn: parent; text: "Allow"; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
                    TapHandler {
                        onTapped: {
                            broker.recordPromptDecision("org.lunaos.videocall", "Camera (Integrated HD)", root.selectedScope, true)
                            root.closed()
                        }
                    }
                }
            }
        }
    }
}
