// Real Interactive PTY Terminal
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

Rectangle {
    id: root
    property var desktop
    property bool windowActive: false
    color: "#F20A0F1D"

    function focusTerminal() {
        if (windowActive) Qt.callLater(() => cmdInput.forceActiveFocus())
    }

    onWindowActiveChanged: focusTerminal()
    Component.onCompleted: focusTerminal()

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 8

        Flickable {
            id: outScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: outText.implicitHeight + 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            TextEdit {
                id: outText
                width: outScroll.width
                text: terminalService.output
                readOnly: true
                selectByMouse: true
                cursorVisible: false
                color: "#E2E8F0"
                font.family: Theme.monoFont
                font.pixelSize: 12
                wrapMode: TextEdit.WrapAnywhere
                textFormat: TextEdit.PlainText
                onTextChanged: Qt.callLater(() => outScroll.contentY = Math.max(0, outScroll.contentHeight - outScroll.height))
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: "#28FFFFFF" }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Text {
                text: "›"
                color: "#38BDF8"
                font.family: Theme.monoFont
                font.pixelSize: 16
                font.weight: Font.DemiBold
            }
            TextInput {
                id: cmdInput
                Layout.fillWidth: true
                enabled: root.windowActive
                color: "#FFFFFF"
                font.family: Theme.monoFont
                font.pixelSize: 12
                selectionColor: Theme.accent
                echoMode: terminalService.inputEchoEnabled ? TextInput.Normal : TextInput.Password
                activeFocusOnTab: true
                onAccepted: {
                    terminalService.sendInput(text + "\n")
                    text = ""
                }
                Keys.onPressed: function(event) {
                    if ((event.key === Qt.Key_C || event.key === Qt.Key_D) &&
                            (event.modifiers & Qt.ControlModifier)) {
                        terminalService.sendControl(event.key === Qt.Key_C ? 3 : 4)
                        event.accepted = true
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: terminalService.inputEchoEnabled ? "Enter a command…" : "Password (input hidden)…"
                    color: "#718096"
                    font.family: Theme.monoFont
                    font.pixelSize: 12
                    visible: parent.text.length === 0
                }
            }
        }
    }
}
