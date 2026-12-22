// Floating Individual Liquid Glass Capsule Control Center (matches reference screenshot!)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property bool opened: false
    signal openSettings()

    width: 348
    height: ccCol.implicitHeight
    visible: opacity > 0.01
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 0.95
    transformOrigin: Item.TopRight

    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack; easing.overshoot: 1.08 } }

    ColumnLayout {
        id: ccCol
        width: parent.width
        spacing: 12

        // Top row: 3 floating connectivity capsules + Media glass card (exact fixed widths — zero clipping)
        Row {
            width: root.width
            spacing: 12

            Column {
                width: 168
                spacing: 10

                Repeater {
                    model: [
                        { title: "Network", sub: sysStats.netStatus },
                        { title: "Bluetooth", sub: sysStats.bluetoothStatus },
                        { title: "Privacy", sub: broker.activeCaptureCount > 0 ? (broker.activeCaptureCount + " active") : "Idle" }
                    ]
                    delegate: Rectangle {
                        width: 168
                        height: 54
                        radius: 27
                        color: "#52325484"
                        border.color: "#5EFFFFFF"
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 12
                            spacing: 10

                            Rectangle {
                                width: 38; height: 38; radius: 19
                                color: "#FFFFFF"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.title === "Network" ? "◉" : modelData.title === "Bluetooth" ? "✦" : "◈"
                                    color: "#2563EB"
                                    font.pixelSize: 16
                                    font.weight: Font.Bold
                                }
                            }
                            Column {
                                Layout.fillWidth: true
                                Text { text: modelData.title; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                                Text { width: parent.width; elide: Text.ElideRight; text: modelData.sub; color: "#D9FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 11 }
                            }
                        }
                    }
                }
            }

            // Right top: Now Playing floating glass card + two round buttons
            Column {
                width: 168
                spacing: 12

                Rectangle {
                    width: 168
                    height: 120
                    radius: 26
                    color: "#52325484"
                    border.color: "#5EFFFFFF"
                    border.width: 1

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 8

                        Rectangle { width: 34; height: 34; radius: 9; color: "#28FFFFFF" }
                        Text { text: "Not Playing"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.DemiBold }
                        RowLayout {
                            Layout.fillWidth: true
                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "«"; color: "#CCFFFFFF"; font.pixelSize: 18 }
                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "▶"; color: "#FFFFFF"; font.pixelSize: 18 }
                            Text { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: "»"; color: "#CCFFFFFF"; font.pixelSize: 18 }
                        }
                    }
                }

                Row {
                    width: 168
                    spacing: 12

                    Rectangle {
                        width: 78; height: 50; radius: 25
                        color: "#52325484"; border.color: "#5EFFFFFF"; border.width: 1
                        Text { anchors.centerIn: parent; text: "▤"; color: "#FFFFFF"; font.pixelSize: 18 }
                        TapHandler { onTapped: root.openSettings() }
                    }
                    Rectangle {
                        width: 78; height: 50; radius: 25
                        color: "#52325484"; border.color: "#5EFFFFFF"; border.width: 1
                        Text { anchors.centerIn: parent; text: "❏"; color: "#FFFFFF"; font.pixelSize: 17 }
                        TapHandler { onTapped: luna.cycleWallpaper() }
                    }
                }
            }
        }

        // Middle row: Theme / Wallpaper / Focus capsule
        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            Rectangle {
                width: 58; height: 58; radius: 29
                color: "#52325484"; border.color: "#5EFFFFFF"; border.width: 1
                Text { anchors.centerIn: parent; text: luna.darkMode ? "◐" : "☀"; color: "#FFFFFF"; font.pixelSize: 20 }
                TapHandler { onTapped: luna.toggleAppearance() }
            }
            Rectangle {
                width: 58; height: 58; radius: 29
                color: "#52325484"; border.color: "#5EFFFFFF"; border.width: 1
                Text { anchors.centerIn: parent; text: "▭"; color: "#FFFFFF"; font.pixelSize: 19 }
                TapHandler { onTapped: luna.cycleWallpaper() }
            }
            Rectangle {
                Layout.fillWidth: true; height: 58; radius: 29
                color: luna.focusMode ? "#7A5E5CE6" : "#52325484"
                border.color: "#5EFFFFFF"; border.width: 1
                RowLayout {
                    anchors.centerIn: parent; spacing: 10
                    Rectangle {
                        width: 34; height: 34; radius: 17; color: "#36FFFFFF"
                        Text { anchors.centerIn: parent; text: "☾"; color: "#FFFFFF"; font.pixelSize: 16 }
                    }
                    Text { text: "Focus"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 14; font.weight: Font.DemiBold }
                }
                TapHandler { onTapped: luna.focusMode = !luna.focusMode }
            }
        }

        // Display capsule slider
        Rectangle {
            Layout.fillWidth: true
            height: 58
            radius: 29
            color: "#52325484"
            border.color: "#5EFFFFFF"
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 6

                Text { text: luna.brightness >= 0 ? ("Display · " + luna.brightness + "%") : "Display · Unavailable"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    Text { text: "☼"; color: "#FFFFFF"; font.pixelSize: 14 }
                    Rectangle {
                        Layout.fillWidth: true; height: 5; radius: 3; color: "#48FFFFFF"
                        Rectangle { height: parent.height; width: luna.brightness >= 0 ? parent.width * (luna.brightness / 100.0) : 0; radius: 3; color: "#FFFFFF" }
                    }
                    Text { text: "☀"; color: "#FFFFFF"; font.pixelSize: 14 }
                }
            }
        }

        // Sound capsule slider
        Rectangle {
            Layout.fillWidth: true
            height: 58
            radius: 29
            color: "#52325484"
            border.color: "#5EFFFFFF"
            border.width: 1

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 18
                anchors.topMargin: 10
                anchors.bottomMargin: 10
                spacing: 6

                Text { text: luna.volume >= 0 ? ("Sound · " + luna.volume + "%") : "Sound · No mixer"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold }
                RowLayout {
                    Layout.fillWidth: true; spacing: 10
                    Text { text: "♪"; color: "#FFFFFF"; font.pixelSize: 14 }
                    Rectangle {
                        Layout.fillWidth: true; height: 5; radius: 3; color: "#48FFFFFF"
                        Rectangle { height: parent.height; width: luna.volume >= 0 ? parent.width * (luna.volume / 100.0) : 0; radius: 3; color: "#FFFFFF" }
                    }
                    Rectangle {
                        width: 24; height: 24; radius: 12; color: "#FFFFFF"
                        Text { anchors.centerIn: parent; text: "◉"; color: "#2563EB"; font.pixelSize: 12 }
                    }
                }
            }
        }

        // Edit Controls pill
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            width: 112; height: 28; radius: 14
            color: "#4DFFFFFF"
            border.color: "#66FFFFFF"; border.width: 1
            Text { anchors.centerIn: parent; text: "Edit Controls"; color: "#FFFFFF"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium }
            TapHandler { onTapped: root.openSettings() }
        }
    }
}
