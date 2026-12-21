// Semantic status badge / pill
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Rectangle {
    id: root
    property string text: ""
    property string tone: "neutral" // neutral, accent, ok, warn, danger, vm

    implicitWidth: label.implicitWidth + 16
    implicitHeight: 21
    radius: 11
    color: {
        switch (tone) {
        case "accent": return Theme.accentSoft
        case "ok": return Theme.okSoft
        case "warn": return Theme.warnSoft
        case "danger": return Theme.dangerSoft
        case "vm": return Theme.vmPurpleSoft
        default: return Theme.controlBg
        }
    }
    border.color: {
        switch (tone) {
        case "accent": return Theme.accent
        case "ok": return Theme.ok
        case "warn": return Theme.warn
        case "danger": return Theme.danger
        case "vm": return Theme.vmPurple
        default: return Theme.border
        }
    }
    border.width: 0.8

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        font.family: Theme.uiFont
        font.pixelSize: 10
        font.weight: Font.DemiBold
        color: {
            switch (root.tone) {
            case "accent": return Theme.accent
            case "ok": return Theme.ok
            case "warn": return Theme.warn
            case "danger": return Theme.danger
            case "vm": return Theme.vmPurple
            default: return Theme.textMuted
            }
        }
    }
}
