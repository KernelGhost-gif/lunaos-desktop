// Apps & Compatibility Center — Native, Flatpak, Ubuntu, Debian, AppImage, X11
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

Flickable {
    id: root
    property var desktop
    contentHeight: col.implicitHeight + 36
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    ColumnLayout {
        id: col
        width: parent.width - 40
        x: 20
        y: 18
        spacing: 14

        Text { text: "Apps & Compatibility"; color: Theme.text; font.pixelSize: 22; font.weight: Font.Bold }
        Text {
            Layout.fillWidth: true; wrapMode: Text.WordWrap
            text: "Run native LunaOS apps alongside Flatpak, Ubuntu, Debian, AppImage, and legacy X11 software in isolated environments."
            color: Theme.textMuted; font.pixelSize: 13
        }

        GlassPanel {
            Layout.fillWidth: true
            Layout.preferredHeight: rtCol.implicitHeight
            panelRadius: 16

            Column {
                id: rtCol
                anchors.left: parent.left
                anchors.right: parent.right

                Repeater {
                    model: appCompat.runtimes
                    delegate: Item {
                        width: rtCol.width
                        height: 66

                        AppIcon {
                            id: rtIcon
                            anchors.left: parent.left; anchors.leftMargin: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38; height: 38; fullArtwork: true
                            source: modelData.kind === "native" ? "../assets/app-icons/about.svg"
                                  : modelData.kind === "flatpak" ? "../assets/app-icons/apps.svg"
                                  : modelData.kind === "ubuntu" || modelData.kind === "debian" ? "../assets/app-icons/terminal.svg"
                                  : "../assets/app-icons/files.svg"
                        }

                        Column {
                            anchors.left: rtIcon.right; anchors.leftMargin: 13
                            anchors.right: rtBadge.left; anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text { text: modelData.name; color: Theme.text; font.pixelSize: 13; font.weight: Font.DemiBold }
                            Text { width: parent.width; elide: Text.ElideRight; text: modelData.desc; color: Theme.textMuted; font.pixelSize: 12 }
                        }

                        StatusPill {
                            id: rtBadge
                            anchors.right: parent.right; anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.available ? "Ready" : "Optional"
                            tone: modelData.available ? "ok" : "neutral"
                        }

                        Rectangle {
                            visible: index < appCompat.runtimes.length - 1
                            anchors.left: parent.left; anchors.leftMargin: 65
                            anchors.right: parent.right; anchors.rightMargin: 14
                            anchors.bottom: parent.bottom
                            height: 1; color: Theme.border; opacity: 0.55
                        }
                    }
                }
            }
        }

        GlassPanel {
            Layout.fillWidth: true
            Layout.preferredHeight: tipCol.implicitHeight + 24
            panelRadius: 14

            ColumnLayout {
                id: tipCol
                anchors.fill: parent; anchors.margins: 12; spacing: 4
                Text { text: "Quick commands"; color: Theme.text; font.pixelSize: 12; font.weight: Font.DemiBold }
                Text { text: "luna-pkg install-flatpak <app-id>   ·   luna-pkg ubuntu-exec <cmd>   ·   luna-pkg debian-exec <cmd>"; color: Theme.textMuted; font.family: Theme.monoFont; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true }
            }
        }
    }
}
