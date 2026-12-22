// Brokered Permission Sheet (bound strictly to real broker.pendingRequest — zero fake data)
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
        color: "#66000000"
        TapHandler { onTapped: root.closed() }
    }

    // Honest empty state when no real permission request is queued
    GlassPanel {
        anchors.centerIn: parent
        visible: !broker.hasPendingRequest
        width: Math.min(400, parent.width - 40)
        height: emptyCol.implicitHeight + 40
        elevated: true
        panelRadius: 22

        ColumnLayout {
            id: emptyCol
            anchors.fill: parent
            anchors.margins: 20
            spacing: 12

            Text { text: "No Pending Permission Requests"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.Bold }
            Text {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: "No application is currently requesting access to your camera, microphone, screen, or files."
                color: Theme.textMuted; font.pixelSize: 12
            }
            Rectangle {
                Layout.alignment: Qt.AlignRight
                width: 78; height: 32; radius: 16; color: Theme.controlBg
                Text { anchors.centerIn: parent; text: "Close"; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
                TapHandler { onTapped: root.closed() }
            }
        }
    }

    // Active brokered request card (populated solely from broker.pendingRequest)
    GlassPanel {
        anchors.centerIn: parent
        visible: broker.hasPendingRequest
        width: Math.min(460, parent.width - 40)
        height: dialogCol.implicitHeight + 36
        elevated: true
        panelRadius: 22

        ColumnLayout {
            id: dialogCol
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Text {
                    text: "PERMISSION REQUEST"
                    font.family: Theme.monoFont; font.pixelSize: 10; font.weight: Font.Bold; color: Theme.accent
                }
                Text {
                    text: "Allow " + (broker.pendingRequest.appName || broker.pendingRequest.appId || "App")
                        + " to access " + (broker.pendingRequest.resource || "requested resource") + "?"
                    font.family: Theme.uiFont; font.pixelSize: 16; font.weight: Font.Bold; color: Theme.text
                    wrapMode: Text.WordWrap; Layout.fillWidth: true
                }
            }

            GlassPanel {
                Layout.fillWidth: true
                Layout.preferredHeight: idGrid.implicitHeight + 20
                panelRadius: 12

                GridLayout {
                    id: idGrid
                    anchors.fill: parent; anchors.margins: 10
                    columns: 2; columnSpacing: 12; rowSpacing: 5

                    Text { text: "App ID"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: broker.pendingRequest.appId || "—"; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 11 }
                    Text { text: "Publisher"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: broker.pendingRequest.publisher || "Unverified"; color: broker.pendingRequest.verified ? Theme.ok : Theme.warn; font.pixelSize: 11 }
                    Text { text: "Digest"; color: Theme.textDim; font.pixelSize: 11 }
                    Text { text: broker.pendingRequest.digest || "—"; color: Theme.text; font.family: Theme.monoFont; font.pixelSize: 11 }
                }
            }

            Text {
                Layout.fillWidth: true
                visible: (broker.pendingRequest.reason || "").length > 0
                text: broker.pendingRequest.reason || ""
                color: Theme.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 8
                Repeater {
                    model: [
                        { id: "Once", title: "One-time", sub: "Single use" },
                        { id: "ThisSession", title: "This session", sub: "Revocable anytime" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true; height: 48; radius: 12
                        color: root.selectedScope === modelData.id ? Theme.accentSoft : Theme.controlBg
                        border.color: root.selectedScope === modelData.id ? Theme.accent : Theme.border
                        Column {
                            anchors.centerIn: parent; spacing: 1
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.title; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                            Text { anchors.horizontalCenter: parent.horizontalCenter; text: modelData.sub; color: Theme.textMuted; font.pixelSize: 10 }
                        }
                        TapHandler { onTapped: root.selectedScope = modelData.id }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true; spacing: 10
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 116; height: 34; radius: 17; color: Theme.accent
                    Text { anchors.centerIn: parent; text: "Deny (Default)"; color: "#0B1211"; font.pixelSize: 12; font.weight: Font.DemiBold }
                    TapHandler {
                        onTapped: {
                            broker.recordPromptDecision(
                                broker.pendingRequest.appId || "",
                                broker.pendingRequest.resource || "",
                                root.selectedScope, false)
                            broker.clearPendingRequest()
                            root.closed()
                        }
                    }
                }
                Rectangle {
                    width: 74; height: 34; radius: 17; color: Theme.controlBg; border.color: Theme.borderStrong
                    Text { anchors.centerIn: parent; text: "Allow"; color: Theme.text; font.pixelSize: 12; font.weight: Font.Medium }
                    TapHandler {
                        onTapped: {
                            broker.recordPromptDecision(
                                broker.pendingRequest.appId || "",
                                broker.pendingRequest.resource || "",
                                root.selectedScope, true)
                            root.closed()
                        }
                    }
                }
            }
        }
    }
}
