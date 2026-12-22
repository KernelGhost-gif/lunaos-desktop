// Privacy Preferences — Detached Floating Glass Sidebar & Exact Row Alignment
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property var desktop
    property string activeSection: "permissions"

    RowLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10

        // Latest macOS detached floating frosted glass sidebar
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

                Repeater {
                    model: [
                        { id: "permissions", label: "Permissions", icon: "../assets/app-icons/privacy.svg" },
                        { id: "network", label: "Network", icon: "../assets/app-icons/search.svg" },
                        { id: "activity", label: "Activity", icon: "../assets/app-icons/terminal.svg" }
                    ]
                    delegate: Rectangle {
                        Layout.fillWidth: true
                        height: 36
                        radius: 10
                        color: root.activeSection === modelData.id ? Theme.accentSoft : (navHover.hovered ? Theme.controlBg : "transparent")
                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 10
                            AppIcon { width: 20; height: 20; source: modelData.icon; fullArtwork: true }
                            Text {
                                Layout.fillWidth: true
                                text: modelData.label
                                font.family: Theme.uiFont
                                font.pixelSize: 13
                                font.weight: root.activeSection === modelData.id ? Font.DemiBold : Font.Normal
                                color: Theme.text
                            }
                        }
                        HoverHandler { id: navHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: root.activeSection = modelData.id }
                    }
                }

                Item { Layout.fillHeight: true }
            }
        }

        // Main spacious area
        Flickable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: contentCol.implicitHeight + 36
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: contentCol
                width: parent.width - 28
                x: 14
                y: 12
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 16

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Text {
                            text: root.activeSection === "permissions" ? "Permissions"
                                 : root.activeSection === "network" ? "Network" : "Activity"
                            font.family: Theme.uiFont
                            font.pixelSize: 22
                            font.weight: Font.Bold
                            color: Theme.text
                        }
                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            text: root.activeSection === "permissions"
                                ? "Apps that currently have access to your devices or files."
                                : root.activeSection === "network"
                                ? "Apps only connect to addresses they have permission to reach."
                                : "Recent permission and connection events."
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            color: Theme.textMuted
                        }
                    }

                    Rectangle {
                        visible: root.activeSection === "permissions" && broker.hasPendingRequest
                        Layout.alignment: Qt.AlignVCenter
                        width: 126
                        height: 32
                        radius: 16
                        color: reqHover.hovered ? Qt.lighter(Theme.accent, 1.12) : Theme.accent
                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                        Text {
                            anchors.centerIn: parent
                            text: "Review Request"
                            color: "#0B1211"
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }
                        HoverHandler { id: reqHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { if (root.desktop) root.desktop.promptOpen = true } }
                    }
                }

                // Pixel-aligned permissions list (uses anchors + fixed right column so rows NEVER shift)
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(64, grantCol.implicitHeight)
                    visible: root.activeSection === "permissions"
                    panelRadius: 16

                    Text {
                        visible: broker.rowCount() === 0
                        anchors.centerIn: parent
                        text: "No active app permissions."
                        color: Theme.textDim; font.pixelSize: 12
                    }

                    Column {
                        id: grantCol
                        anchors.left: parent.left
                        anchors.right: parent.right

                        Repeater {
                            model: broker
                            delegate: Item {
                                width: grantCol.width
                                height: 68

                                AppIcon {
                                    id: rowIcon
                                    anchors.left: parent.left
                                    anchors.leftMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 38
                                    height: 38
                                    fullArtwork: true
                                    source: model.resourceKind === "microphone"
                                        ? "../assets/app-icons/music.svg"
                                        : model.resourceKind === "screen"
                                        ? "../assets/app-icons/photos.svg"
                                        : model.resourceKind === "file"
                                        ? "../assets/app-icons/files.svg"
                                        : model.resourceKind === "clipboard"
                                        ? "../assets/app-icons/notes.svg"
                                        : "../assets/app-icons/lock.svg"
                                }

                                Column {
                                    anchors.left: rowIcon.right
                                    anchors.leftMargin: 13
                                    anchors.right: scopeText.left
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Row {
                                        spacing: 7
                                        Text {
                                            text: model.appName
                                            color: Theme.text
                                            font.family: Theme.uiFont
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                        }
                                        Rectangle {
                                            visible: model.capturing && model.status === "Active"
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 7; height: 7; radius: 4
                                            color: "#FF9F0A"
                                        }
                                    }

                                    Text {
                                        width: parent.width
                                        elide: Text.ElideRight
                                        text: model.resource
                                        color: Theme.textMuted
                                        font.family: Theme.uiFont
                                        font.pixelSize: 12
                                    }
                                }

                                Text {
                                    id: scopeText
                                    anchors.right: actionBtn.left
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 78
                                    horizontalAlignment: Text.AlignRight
                                    visible: model.status === "Active"
                                    text: model.scope === "Once" ? "Once" : "This session"
                                    color: Theme.textDim
                                    font.family: Theme.uiFont
                                    font.pixelSize: 11
                                }

                                Item {
                                    id: actionBtn
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 72
                                    height: 28

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 14
                                        visible: model.status === "Active"
                                        color: stopHover.hovered ? Theme.danger : Theme.controlBg
                                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                                        Text {
                                            anchors.centerIn: parent
                                            text: model.capturing ? "Stop" : "Remove"
                                            color: stopHover.hovered ? "#FFFFFF" : Theme.text
                                            font.family: Theme.uiFont
                                            font.pixelSize: 12
                                            font.weight: Font.Medium
                                        }
                                        HoverHandler { id: stopHover; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: broker.revokeGrant(model.grantId) }
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: model.status !== "Active"
                                        text: "Off"
                                        color: Theme.textDim
                                        font.family: Theme.uiFont
                                        font.pixelSize: 12
                                    }
                                }

                                Rectangle {
                                    visible: index < broker.rowCount() - 1
                                    anchors.left: parent.left
                                    anchors.leftMargin: 65
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.bottom: parent.bottom
                                    height: 1
                                    color: Theme.border
                                    opacity: 0.55
                                }
                            }
                        }
                    }
                }

                // Network rules
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(64, netCol.implicitHeight)
                    visible: root.activeSection === "network"
                    panelRadius: 16

                    Text {
                        visible: broker.egressRules.length === 0
                        anchors.centerIn: parent
                        text: "No egress rules configured (default deny)."
                        color: Theme.textDim; font.pixelSize: 12
                    }

                    Column {
                        id: netCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        Repeater {
                            model: broker.egressRules
                            delegate: Item {
                                width: netCol.width
                                height: 58
                                Column {
                                    anchors.left: parent.left; anchors.leftMargin: 16
                                    anchors.right: netPill.left; anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Text { text: modelData.app; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Text { text: modelData.endpoint; color: Theme.textMuted; font.pixelSize: 12 }
                                }
                                StatusPill {
                                    id: netPill
                                    anchors.right: parent.right; anchors.rightMargin: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.allowed ? "Allowed" : "Offline"
                                    tone: modelData.allowed ? "ok" : "neutral"
                                }
                            }
                        }
                    }
                }

                // Activity log
                GlassPanel {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.max(64, actCol.implicitHeight)
                    visible: root.activeSection === "activity"
                    panelRadius: 16

                    Text {
                        visible: broker.auditEvents.length === 0
                        anchors.centerIn: parent
                        text: "No recorded permission activity yet."
                        color: Theme.textDim; font.pixelSize: 12
                    }

                    Column {
                        id: actCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        Repeater {
                            model: broker.auditEvents
                            delegate: Item {
                                width: actCol.width
                                height: 56
                                Column {
                                    anchors.left: parent.left; anchors.leftMargin: 16
                                    anchors.right: actTime.left; anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Text { text: modelData.event; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                                    Text { width: parent.width; elide: Text.ElideRight; text: modelData.detail; color: Theme.textMuted; font.pixelSize: 11 }
                                }
                                Text {
                                    id: actTime
                                    anchors.right: parent.right; anchors.rightMargin: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.time
                                    color: Theme.textDim
                                    font.family: Theme.monoFont
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
