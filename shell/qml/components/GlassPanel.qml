// Frosted Glass Surface Panel with crisp hairline & top specular edge
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property bool elevated: false
    property real panelRadius: Theme.panelRadius

    radius: panelRadius
    color: elevated ? Theme.windowBg : Theme.cardBg
    border.color: elevated ? Theme.borderStrong : Theme.border
    border.width: 1

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: root.radius * 0.55
        anchors.rightMargin: root.radius * 0.55
        anchors.topMargin: 1
        height: 1
        color: Theme.specularHighlight
    }
}
