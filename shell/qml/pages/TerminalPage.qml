// Real Interactive Terminal (wired to C++ TerminalService)
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import LunaOS

Rectangle {
    id: root
    property var desktop
    color: "#DC0A0F1D"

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

            Text {
                id: outText
                width: outScroll.width
                text: terminalService.output
                color: "#E2E8F0"
                font.family: Theme.monoFont
                font.pixelSize: 12
                wrapMode: Text.WrapAnywhere
                lineHeight: 1.35
                onTextChanged: outScroll.contentY = Math.max(0, outScroll.contentHeight - outScroll.height)
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: "#28FFFFFF" }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: terminalService.cwd + " %"
                color: "#38BDF8"
                font.family: Theme.monoFont
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            TextInput {
                id: cmdInput
                Layout.fillWidth: true
                color: "#FFFFFF"
                font.family: Theme.monoFont
                font.pixelSize: 12
                selectionColor: Theme.accent
                focus: true
                onAccepted: {
                    terminalService.runCommand(text)
                    text = ""
                }
            }
        }
    }
}
