// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    visible: true
    width: 1440
    height: 900
    minimumWidth: 1080
    minimumHeight: 720
    title: "LunaOS Installer"
    color: "#091321"

    property int step: installer.demo ? 1 : 0
    property string selectedDisk: installer.demo ? "/dev/vda" : ""
    property string account: "luna"
    property string password: ""
    property bool eraseConfirmed: false
    readonly property color white: "#edf4ff"
    readonly property color subdued: "#9aabc4"
    readonly property color mint: "#a2eee5"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: "#162b43" }
            GradientStop { position: 0.52; color: "#0b1729" }
            GradientStop { position: 1; color: "#070f1c" }
        }
    }
    Rectangle {
        width: 660; height: 660; radius: 330
        x: root.width - 400; y: -390
        color: "#647fd0"; opacity: 0.10
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 24
        spacing: 20

        Rectangle {
            Layout.preferredWidth: 258
            Layout.fillHeight: true
            radius: 24
            color: "#101c2e"
            border.color: "#30435d"
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 23
                spacing: 0
                RowLayout {
                    spacing: 12
                    Image {
                        source: "qrc:/qt/qml/LunaOSInstaller/assets/lunaos-mark.svg"
                        sourceSize: Qt.size(48, 48)
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 48
                    }
                    ColumnLayout {
                        spacing: 3
                        Label { text: "L U N A O S"; color: white; font.pixelSize: 16; font.weight: Font.DemiBold }
                        Label { text: "SYSTEM INSTALLER"; color: "#8297b2"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.5 }
                    }
                }
                Rectangle { Layout.fillWidth: true; Layout.topMargin: 26; Layout.bottomMargin: 26; height: 1; color: "#293b54" }
                Label { text: "SETUP JOURNEY"; color: "#7e91ac"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.7 }
                Repeater {
                    model: ["Welcome", "Storage", "Your account", "Review"]
                    delegate: RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 22
                        spacing: 12
                        Rectangle {
                            width: 32; height: 32; radius: 11
                            color: root.step === index ? "#c8f3ed" : root.step > index ? "#24444b" : "#1c2a40"
                            border.color: root.step === index ? mint : "#344960"
                            Label {
                                anchors.centerIn: parent
                                text: root.step > index ? "✓" : String(index + 1)
                                color: root.step === index ? "#102431" : root.step > index ? mint : "#8799b2"
                                font.pixelSize: 11; font.weight: Font.Bold
                            }
                        }
                        ColumnLayout {
                            spacing: 3
                            Label { text: modelData; color: root.step === index ? white : "#8799b2"; font.pixelSize: 13; font.weight: root.step === index ? Font.DemiBold : Font.Normal }
                            Label { visible: root.step === index; text: "CURRENT STEP"; color: mint; font.pixelSize: 8; font.weight: Font.Bold; font.letterSpacing: 1.1 }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Rectangle {
                    Layout.fillWidth: true
                    radius: 15
                    color: "#192a40"
                    border.color: "#334861"
                    implicitHeight: 132
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 15
                        spacing: 9
                        RowLayout {
                            Label { text: "✧"; color: "#c3b2fa"; font.pixelSize: 19 }
                            Label { text: installer.demo ? "SAFE PREVIEW" : "LIVE INSTALLER"; color: "#d0dbea"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1 }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: "A Debian-based preview. The custom kernel and full security runtime are still in development."
                            color: "#9eafc5"
                            font.pixelSize: 10
                            wrapMode: Text.WordWrap
                        }
                        Label { text: "VERSION 0.1.0  ·  EXPERIMENTAL"; color: "#7288a5"; font.pixelSize: 8; font.weight: Font.Bold; font.letterSpacing: 0.8 }
                    }
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 15
            RowLayout {
                Layout.fillWidth: true
                Label { text: "INSTALLATION  /  " + ["WELCOME", "STORAGE", "ACCOUNT", "REVIEW"][root.step]; color: "#8da2bd"; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.6 }
                Item { Layout.fillWidth: true }
                Rectangle {
                    radius: 20; color: "#17283d"; border.color: "#354b66"
                    implicitWidth: 115; implicitHeight: 31
                    Label { anchors.centerIn: parent; text: "●  PREVIEW BUILD"; color: mint; font.pixelSize: 8; font.weight: Font.Bold; font.letterSpacing: 0.7 }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 25
                color: "#111d2e"
                border.color: "#2c3d57"
                clip: true
                StackLayout {
                    anchors.fill: parent
                    currentIndex: root.step

                    Item {
                        ColumnLayout {
                            anchors.fill: parent
                            anchors.margins: 52
                            spacing: 0
                            RowLayout {
                                spacing: 9
                                Rectangle { width: 28; height: 2; color: mint }
                                Label { text: "A FRESH START"; color: mint; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 2 }
                            }
                            Item { Layout.preferredHeight: 24 }
                            Label { text: "A quieter kind\nof computing."; color: white; font.pixelSize: 59; font.weight: Font.DemiBold; lineHeight: 0.98 }
                            Label {
                                Layout.fillWidth: true
                                Layout.maximumWidth: 690
                                Layout.topMargin: 16
                                text: "A considered desktop, thoughtful defaults, and a little more room to focus. Let's prepare your LunaOS preview."
                                color: "#a8b8ce"; font.pixelSize: 17; wrapMode: Text.WordWrap
                            }
                            Item { Layout.preferredHeight: 34 }
                            RowLayout {
                                spacing: 12
                                Repeater {
                                    model: [
                                        { icon: "✦", title: "PRIVATE BY DESIGN", subtitle: "Security-first direction" },
                                        { icon: "◌", title: "CALM WORKSPACE", subtitle: "Native LunaOS desktop" },
                                        { icon: "⌁", title: "YOUR OWN MACHINE", subtitle: "A local installation" }
                                    ]
                                    delegate: Rectangle {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 100
                                        radius: 15
                                        color: "#17263a"; border.color: "#344b63"
                                        RowLayout {
                                            anchors.fill: parent; anchors.margins: 13; spacing: 11
                                            Rectangle {
                                                width: 38; height: 38; radius: 12; color: "#20394d"
                                                Label { anchors.centerIn: parent; text: modelData.icon; color: mint; font.pixelSize: 17 }
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true; spacing: 5
                                                Label { text: modelData.title; color: "#e2eaf7"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 0.6 }
                                                Label { text: modelData.subtitle; color: subdued; font.pixelSize: 10; wrapMode: Text.WordWrap }
                                            }
                                        }
                                    }
                                }
                            }
                            Item { Layout.fillHeight: true }
                            Label { text: "Before you begin, back up anything you need to keep."; color: "#8195b0"; font.pixelSize: 11 }
                        }
                    }

                    Item {
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 42; spacing: 13
                            Label { text: "STEP 02  /  STORAGE"; color: mint; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.7 }
                            Label { text: "Where should LunaOS live?"; color: white; font.pixelSize: 31; font.weight: Font.DemiBold }
                            Label { text: "Choose a whole disk with at least 16 GB. The selected disk will be erased."; color: subdued; font.pixelSize: 12 }
                            RowLayout {
                                Label { text: "AVAILABLE DRIVES"; color: "#8da2bd"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1.2 }
                                Item { Layout.fillWidth: true }
                                Button { text: "↻  Refresh"; flat: true; palette.buttonText: mint; onClicked: installer.refresh() }
                            }
                            ListView {
                                id: driveList
                                Layout.fillWidth: true; Layout.fillHeight: true
                                clip: true; spacing: 10
                                model: installer.disks
                                delegate: Rectangle {
                                    required property var modelData
                                    width: driveList.width; height: 78; radius: 14
                                    color: root.selectedDisk === modelData.device ? "#1d3848" : "#17263a"
                                    border.color: root.selectedDisk === modelData.device ? mint : "#30445e"
                                    opacity: modelData.eligible ? 1 : 0.48
                                    RowLayout {
                                        anchors.fill: parent; anchors.margins: 15; spacing: 13
                                        Rectangle {
                                            width: 39; height: 39; radius: 12; color: "#20384c"
                                            Label { anchors.centerIn: parent; text: "▤"; color: mint; font.pixelSize: 18 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true; spacing: 3
                                            Label { text: modelData.name; color: white; font.pixelSize: 13; font.weight: Font.DemiBold }
                                            Label { text: modelData.device + "  ·  " + modelData.detail; color: subdued; font.pixelSize: 10 }
                                        }
                                        Label { text: modelData.size; color: "#d2def0"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        Label { text: !modelData.eligible ? "UNAVAILABLE" : root.selectedDisk === modelData.device ? "✓ SELECTED" : "SELECT"; color: modelData.eligible ? mint : "#8999ad"; font.pixelSize: 8; font.weight: Font.Bold }
                                    }
                                    MouseArea { anchors.fill: parent; enabled: modelData.eligible; onClicked: root.selectedDisk = modelData.device }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 50; radius: 11
                                color: "#2b2029"; border.color: "#624550"
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 10
                                    Label { text: "!"; color: "#efb7ad"; font.pixelSize: 16 }
                                    Label { Layout.fillWidth: true; text: "Back up first. All data on the selected drive will be destroyed."; color: "#dabbb9"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                                }
                            }
                        }
                    }

                    Item {
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 52; spacing: 14
                            Label { text: "STEP 03  /  YOUR ACCOUNT"; color: mint; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.7 }
                            Label { text: "Make it yours."; color: white; font.pixelSize: 34; font.weight: Font.DemiBold }
                            Label { text: "Create the local account for your new desktop."; color: subdued; font.pixelSize: 12 }
                            GridLayout {
                                Layout.topMargin: 22
                                columns: 2; columnSpacing: 18; rowSpacing: 9
                                Label { text: "USERNAME"; color: "#91a4bd"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1 }
                                Label { text: "PASSWORD"; color: "#91a4bd"; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1 }
                                TextField {
                                    id: usernameField
                                    Layout.fillWidth: true; text: root.account
                                    onTextChanged: root.account = text
                                    color: white; placeholderText: "luna"
                                    background: Rectangle { radius: 10; color: "#0b1524"; border.color: usernameField.activeFocus ? mint : "#354861" }
                                }
                                TextField {
                                    id: passwordField
                                    Layout.fillWidth: true; echoMode: TextInput.Password
                                    onTextChanged: root.password = text
                                    color: white; placeholderText: "At least 8 characters"
                                    background: Rectangle { radius: 10; color: "#0b1524"; border.color: passwordField.activeFocus ? mint : "#354861" }
                                }
                            }
                            Rectangle {
                                Layout.topMargin: 12; Layout.fillWidth: true; height: 76; radius: 13
                                color: "#18283b"; border.color: "#30445e"
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 15; spacing: 11
                                    Label { text: "◉"; color: "#b9a8fa"; font.pixelSize: 18 }
                                    Label { Layout.fillWidth: true; text: "Your password creates a local account on this device. Choose a unique password and keep it safe."; color: "#adbed2"; font.pixelSize: 11; wrapMode: Text.WordWrap }
                                }
                            }
                            Item { Layout.fillHeight: true }
                        }
                    }

                    Item {
                        ColumnLayout {
                            anchors.fill: parent; anchors.margins: 44; spacing: 13
                            Label { text: "STEP 04  /  FINAL REVIEW"; color: mint; font.pixelSize: 10; font.weight: Font.Bold; font.letterSpacing: 1.7 }
                            Label { text: "Everything in place."; color: white; font.pixelSize: 34; font.weight: Font.DemiBold }
                            Label { text: "Review the target before continuing."; color: subdued; font.pixelSize: 12 }
                            Rectangle {
                                Layout.fillWidth: true; height: 128; radius: 15
                                color: "#17263a"; border.color: "#30425b"
                                GridLayout {
                                    anchors.fill: parent; anchors.margins: 20; columns: 2; rowSpacing: 11
                                    Label { text: "INSTALL TARGET"; color: subdued; font.pixelSize: 9; font.weight: Font.Bold }
                                    Label { text: "ACCOUNT"; color: subdued; font.pixelSize: 9; font.weight: Font.Bold }
                                    Label { text: root.selectedDisk || "No disk selected"; color: white; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Label { text: root.account; color: white; font.pixelSize: 14; font.weight: Font.DemiBold }
                                    Label { text: "INSTALL PROFILE"; color: subdued; font.pixelSize: 9; font.weight: Font.Bold }
                                    Label { text: "DEVICE NAME"; color: subdued; font.pixelSize: 9; font.weight: Font.Bold }
                                    Label { text: "LunaOS Desktop"; color: white; font.pixelSize: 13; font.weight: Font.DemiBold }
                                    Label { text: "lunaos"; color: white; font.pixelSize: 13; font.weight: Font.DemiBold }
                                }
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 76; radius: 13
                                color: "#2b2029"; border.color: "#654650"
                                RowLayout {
                                    anchors.fill: parent; anchors.margins: 14; spacing: 12
                                    Label { text: "⚠"; color: "#f1b9ac"; font.pixelSize: 20 }
                                    ColumnLayout {
                                        Layout.fillWidth: true; spacing: 3
                                        Label { text: "This action cannot be undone"; color: "#f3d0ca"; font.pixelSize: 12; font.weight: Font.DemiBold }
                                        Label { text: "All files and partitions on " + root.selectedDisk + " will be removed."; color: "#cda9a8"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                                    }
                                }
                            }
                            CheckBox {
                                text: "I understand that the selected disk will be erased."
                                checked: root.eraseConfirmed
                                onToggled: root.eraseConfirmed = checked
                                palette.text: "#d7e2ef"
                            }
                            Rectangle {
                                Layout.fillWidth: true; height: 72; radius: 12
                                color: "#0c1726"; border.color: "#2c3e57"
                                ColumnLayout {
                                    anchors.fill: parent; anchors.margins: 12; spacing: 7
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label { text: installer.busy ? "INSTALLING LUNAOS" : "INSTALLER STATUS"; color: subdued; font.pixelSize: 9; font.weight: Font.Bold; font.letterSpacing: 1 }
                                        Item { Layout.fillWidth: true }
                                        Label { text: installer.progress + "%"; color: mint; font.pixelSize: 11; font.weight: Font.Bold }
                                    }
                                    Rectangle {
                                        Layout.fillWidth: true; height: 5; radius: 3; color: "#2b3d54"
                                        Rectangle { width: parent.width * installer.progress / 100; height: parent.height; radius: 3; color: mint }
                                    }
                                    Label { Layout.fillWidth: true; text: installer.status; color: subdued; font.pixelSize: 9; elide: Text.ElideRight }
                                }
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Label { text: "LUNAOS  ·  EXPERIMENTAL PREVIEW"; color: "#7285a0"; font.pixelSize: 8; font.weight: Font.Bold; font.letterSpacing: 1 }
                Item { Layout.fillWidth: true }
                Button {
                    visible: root.step > 0 && !installer.busy
                    text: "Back"; flat: true; palette.buttonText: "#b8c7d9"
                    onClicked: root.step--
                }
                Button {
                    visible: root.step < 3
                    text: "Continue  →"
                    enabled: root.step === 0 ||
                        (root.step === 1 && root.selectedDisk.length > 0) ||
                        (root.step === 2 && root.account.length > 0 && root.password.length >= 8)
                    onClicked: root.step++
                    background: Rectangle { radius: 11; color: parent.enabled ? "#c3f4ed" : "#43566b" }
                    contentItem: Label { text: parent.text; color: "#102430"; font.pixelSize: 12; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    padding: 13
                }
                Button {
                    visible: root.step === 3
                    text: installer.busy ? "Installing…" : "Erase disk & install"
                    enabled: root.eraseConfirmed && !installer.busy && root.selectedDisk.length > 0 && root.password.length >= 8
                    onClicked: installer.install(root.selectedDisk, root.account, root.password)
                    background: Rectangle { radius: 11; color: parent.enabled ? "#c3f4ed" : "#43566b" }
                    contentItem: Label { text: parent.text; color: "#102430"; font.pixelSize: 12; font.weight: Font.DemiBold; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                    padding: 13
                }
            }
        }
    }
}
