// LunaOS Wallpapers — all 6 user-selected wallpapers
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property int wallpaperIndex: 0

    readonly property var sources: [
        "../assets/wallpapers/silk-dark.jpg",
        "../assets/wallpapers/golden-gate-sunrise.jpg",
        "../assets/wallpapers/golden-gate-night.jpg",
        "../assets/wallpapers/golden-gate-dusk.jpg",
        "../assets/wallpapers/golden-gate-day.jpg",
        "../assets/wallpapers/silk-light.jpg"
    ]

    clip: true

    Rectangle {
        anchors.fill: parent
        color: Theme.desktopBg
    }

    Image {
        anchors.fill: parent
        source: root.sources[Theme.clamp(root.wallpaperIndex, 0, root.sources.length - 1)]
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        smooth: true
        mipmap: true
    }
}
