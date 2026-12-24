// Left-aligned macOS-style traffic light window controls
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property bool active: true
    signal closeClicked()
    signal minimizeClicked()
    signal zoomClicked()

    width: 54
    height: 16

    HoverHandler {
        id: groupHover
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8

        // Close
        Rectangle {
            width: 12
            height: 12
            radius: 6
            color: (root.active || groupHover.hovered) ? Theme.trafficClose : Theme.trafficInactive
            border.color: "#22000000"
            border.width: 0.5
            Text {
                anchors.centerIn: parent
                text: "×"
                font.pixelSize: 10
                font.weight: Font.Bold
                color: "#66000000"
                opacity: groupHover.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.PointingHandCursor; onClicked: root.closeClicked() }
        }

        // Minimize
        Rectangle {
            width: 12
            height: 12
            radius: 6
            color: (root.active || groupHover.hovered) ? Theme.trafficMin : Theme.trafficInactive
            border.color: "#22000000"
            border.width: 0.5
            Text {
                anchors.centerIn: parent
                text: "−"
                font.pixelSize: 11
                font.weight: Font.Bold
                color: "#66402000"
                opacity: groupHover.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.PointingHandCursor; onClicked: root.minimizeClicked() }
        }

        // Zoom / Maximize
        Rectangle {
            width: 12
            height: 12
            radius: 6
            color: (root.active || groupHover.hovered) ? Theme.trafficZoom : Theme.trafficInactive
            border.color: "#22000000"
            border.width: 0.5
            Text {
                anchors.centerIn: parent
                text: "+"
                font.pixelSize: 10
                font.weight: Font.Bold
                color: "#66003D0F"
                opacity: groupHover.hovered ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton; cursorShape: Qt.PointingHandCursor; onClicked: root.zoomClicked() }
        }
    }
}
