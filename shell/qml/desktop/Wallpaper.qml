// LunaOS Wallpapers — Misty Pine + all 6 user wallpapers
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root
    property int wallpaperIndex: 0

    readonly property var sources: [
        "../assets/wallpapers/misty-pine.jpg",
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

    // Subtle atmospheric vignette in selected mineral glass tint so typography floats cleanly
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Theme.withAlpha(Theme.desktopBg, luna.darkMode ? 0.36 : 0.14) }
            GradientStop { position: 0.45; color: Theme.withAlpha(Theme.accentGlow, luna.darkMode ? 0.12 : 0.05) }
            GradientStop { position: 1.0; color: Theme.withAlpha(Theme.desktopBg, luna.darkMode ? 0.56 : 0.22) }
        }
    }
}
