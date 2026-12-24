// LunaOS Secure Login & First-Run Account Setup Screen
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Layouts
import LunaOS

Item {
    id: root
    property string selectedUsername: accounts.activeUsername === "luna" && accounts.primaryUsername.length > 0
        ? accounts.primaryUsername
        : (accounts.activeUsername.length > 0 ? accounts.activeUsername
           : (accounts.accounts.length > 0 ? accounts.accounts[0].username : ""))
    property bool showPassword: false

    // Keep selected user synced when accounts list loads/changes
    Connections {
        target: accounts
        function onAccountsChanged() {
            if (accounts.activeUsername.length > 0) {
                root.selectedUsername = accounts.activeUsername === "luna" && accounts.primaryUsername.length > 0
                    ? accounts.primaryUsername : accounts.activeUsername
            } else if (accounts.accounts.length > 0 && root.selectedUsername.length === 0) {
                root.selectedUsername = accounts.accounts[0].username
            }
        }
    }

    // Atmospheric wallpaper behind lock screen
    Wallpaper {
        anchors.fill: parent
        wallpaperIndex: luna.wallpaperIndex
    }

    // Gentle frosted dark veil so login card feels serene and legible
    Rectangle {
        anchors.fill: parent
        color: Theme.withAlpha(Theme.desktopBg, 0.36)
        HoverHandler { cursorShape: Qt.ArrowCursor }
    }

    // Top-center large calm clock & date
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * 0.11)
        spacing: 2

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: luna.fullDateText
            color: Theme.textMuted
            font.family: Theme.uiFont
            font.pixelSize: 16
            font.weight: Font.Medium
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: luna.clockText
            color: Theme.accentHero
            font.family: Theme.uiFont
            font.pixelSize: 82
            font.weight: Font.Bold
        }
    }

    // Mode A: First-run secure account creation (zero hardcoded accounts!)
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(parent.height * 0.11)
        width: 380
        height: setupCard.implicitHeight
        visible: accounts.needsSetup

        WindowShadow { anchors.fill: parent; shadowRadius: 28; intensity: 0.9 }

        Rectangle {
            id: setupCard
            width: parent.width
            implicitHeight: setupCol.implicitHeight + 44
            radius: 26
            color: Theme.spotlightBg
            border.color: Theme.accentBorder
            border.width: 1

            ColumnLayout {
                id: setupCol
                anchors.fill: parent
                anchors.margins: 22
                spacing: 11

                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    spacing: 10
                    Image {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        source: "../assets/lunaos-mark.svg"
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                    }
                    Text { text: "Create Account"; color: Theme.text; font.family: Theme.uiFont; font.pixelSize: 17; font.weight: Font.Bold }
                }

                // Display Name
                Rectangle {
                    Layout.fillWidth: true; height: 40; radius: 20
                    color: Theme.controlBg; border.color: Theme.border; border.width: 1
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; onPressed: setupDisplay.forceActiveFocus() }
                    TextInput {
                        id: setupDisplay
                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text; font.pixelSize: 13
                        KeyNavigation.tab: setupUser
                        onAccepted: setupUser.forceActiveFocus()
                        HoverHandler { cursorShape: Qt.IBeamCursor }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Display name"; color: Theme.textDim; font.pixelSize: 13; visible: parent.text.length === 0 }
                    }
                }

                // Username
                Rectangle {
                    Layout.fillWidth: true; height: 40; radius: 20
                    color: Theme.controlBg; border.color: Theme.border; border.width: 1
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; onPressed: setupUser.forceActiveFocus() }
                    TextInput {
                        id: setupUser
                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.text; font.pixelSize: 13; font.family: Theme.monoFont
                        KeyNavigation.tab: setupPw
                        onAccepted: setupPw.forceActiveFocus()
                        HoverHandler { cursorShape: Qt.IBeamCursor }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "username"; color: Theme.textDim; font.pixelSize: 13; visible: parent.text.length === 0 }
                    }
                }

                // Password
                Rectangle {
                    Layout.fillWidth: true; height: 40; radius: 20
                    color: Theme.controlBg; border.color: Theme.border; border.width: 1
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; onPressed: setupPw.forceActiveFocus() }
                    TextInput {
                        id: setupPw
                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.text; font.pixelSize: 13
                        KeyNavigation.tab: setupConfirm
                        onAccepted: setupConfirm.forceActiveFocus()
                        HoverHandler { cursorShape: Qt.IBeamCursor }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Password (min 8 characters)"; color: Theme.textDim; font.pixelSize: 13; visible: parent.text.length === 0 }
                    }
                }

                // Live strength bar
                RowLayout {
                    id: strengthRow
                    Layout.fillWidth: true; spacing: 5
                    readonly property int strength: accounts.passwordStrength(setupPw.text)
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            Layout.fillWidth: true; height: 3; radius: 2
                            color: index < strengthRow.strength
                                ? (strengthRow.strength <= 1 ? Theme.danger : strengthRow.strength === 2 ? Theme.warn : Theme.ok)
                                : Theme.controlBg
                            Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                        }
                    }
                }

                // Confirm Password
                Rectangle {
                    Layout.fillWidth: true; height: 40; radius: 20
                    color: Theme.controlBg; border.color: Theme.border; border.width: 1
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; onPressed: setupConfirm.forceActiveFocus() }
                    TextInput {
                        id: setupConfirm
                        anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16
                        verticalAlignment: TextInput.AlignVCenter
                        echoMode: TextInput.Password
                        color: Theme.text; font.pixelSize: 13
                        HoverHandler { cursorShape: Qt.IBeamCursor }
                        onAccepted: {
                            accounts.createInitialAccount(setupDisplay.text, setupUser.text, setupPw.text, setupConfirm.text)
                        }
                        Text { anchors.verticalCenter: parent.verticalCenter; text: "Confirm password"; color: Theme.textDim; font.pixelSize: 13; visible: parent.text.length === 0 }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    visible: accounts.lastError.length > 0
                    text: accounts.lastError
                    color: Theme.danger
                    font.pixelSize: 11
                }

                Rectangle {
                    Layout.fillWidth: true; height: 42; radius: 21
                    color: createHov.hovered ? Qt.lighter(Theme.accent, 1.08) : Theme.accent
                    Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                    Text { anchors.centerIn: parent; text: "Continue"; color: "#0B1211"; font.family: Theme.uiFont; font.pixelSize: 13; font.weight: Font.Bold }
                    HoverHandler { id: createHov; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (accounts.createInitialAccount(setupDisplay.text, setupUser.text, setupPw.text, setupConfirm.text)) {
                                setupPw.text = ""
                                setupConfirm.text = ""
                            }
                        }
                    }
                }
            }
        }
    }

    // Mode B: Returning user sign-in / account switcher
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Math.round(parent.height * 0.14)
        spacing: 14
        visible: !accounts.needsSetup

        // Account avatar switcher row
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 18

            Repeater {
                model: accounts.accounts
                delegate: Column {
                    spacing: 7
                    readonly property bool isSelected: root.selectedUsername === modelData.username

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: isSelected ? 74 : 58
                        height: width
                        radius: width / 2
                        color: isSelected ? Theme.withAlpha(Theme.accent, 0.34) : Theme.spotlightBg
                        border.color: isSelected ? Theme.accentHero : Theme.border
                        border.width: isSelected ? 2 : 1
                        Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutBack } }

                        Text {
                            anchors.centerIn: parent
                            text: modelData.initials
                            color: Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: isSelected ? 26 : 20
                            font.weight: Font.Bold
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        TapHandler {
                            onTapped: {
                                root.selectedUsername = modelData.username
                                accounts.clearError()
                                loginPw.forceActiveFocus()
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.displayName
                        color: isSelected ? Theme.text : Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: isSelected ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }

        // Sleek full-pill password input
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 274
            height: 44
            radius: 22
            color: Theme.spotlightBg
            border.color: Theme.accentBorder
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 18
                anchors.rightMargin: 6
                spacing: 8

                TextInput {
                    id: loginPw
                    Layout.fillWidth: true
                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 13
                    enabled: accounts.lockoutSecondsRemaining <= 0
                    HoverHandler { cursorShape: Qt.IBeamCursor }
                    onAccepted: {
                        if (accounts.login(root.selectedUsername, text)) {
                            text = ""
                        } else {
                            text = ""
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: accounts.lockoutSecondsRemaining > 0
                            ? "Locked (" + accounts.lockoutSecondsRemaining + "s)"
                            : "Enter Password"
                        color: Theme.textDim
                        font.pixelSize: 13
                        visible: parent.text.length === 0
                    }
                }

                Rectangle {
                    width: 32; height: 32; radius: 16
                    color: Theme.accent
                    Text { anchors.centerIn: parent; text: "→"; color: "#0B1211"; font.pixelSize: 16; font.weight: Font.Bold }
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            accounts.login(root.selectedUsername, loginPw.text)
                            loginPw.text = ""
                        }
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: accounts.lastError.length > 0
            text: accounts.lastError
            color: Theme.danger
            font.pixelSize: 12
        }
    }

    // Quiet bottom status bar on lock screen
    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        spacing: 14

        Text { text: Theme.p.name; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 11 }
        Text { text: "·"; color: Theme.textDim; font.pixelSize: 11 }
        Text { text: sysStats.netStatus; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 11 }
        Text { text: "·"; color: Theme.textDim; font.pixelSize: 11 }
        Text { text: sysStats.batteryText; color: Theme.textDim; font.family: Theme.monoFont; font.pixelSize: 11 }
    }
}
