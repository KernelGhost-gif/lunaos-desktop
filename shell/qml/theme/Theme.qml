// LunaOS Theme Singleton — 5 Curated Mineral Glass Palettes (colourful, unique, clean)
// SPDX-License-Identifier: GPL-3.0-only
pragma Singleton
import QtQuick

QtObject {
    id: theme

    property bool darkMode: true
    property int accentIndex: 0        // 0: Misty Pine, 1: Sea Glass, 2: Dusk Iris, 3: Amber Smoke, 4: Glacier Slate
    property double glassOpacity: 0.68
    property double rimGlow: 0.55
    property bool reducedTransparency: false
    property bool reducedMotion: false

    // Curated mineral glass palettes (rich yet atmospheric, never sprayed-paint)
    readonly property var palettes: [
        { name: "Misty Pine",    primary: "#7FB89C", hero: "#C7E2D2", secondary: "#D8A56E", glass: "#0B1211", glow: "#2B5B4A" },
        { name: "Sea Glass",     primary: "#63B8C4", hero: "#C6EAEE", secondary: "#8EB7D6", glass: "#0A1318", glow: "#1E5B69" },
        { name: "Dusk Iris",     primary: "#9E8CD9", hero: "#DBD2F2", secondary: "#D4A0B6", glass: "#110E1A", glow: "#493978" },
        { name: "Amber Smoke",   primary: "#D69E5C", hero: "#F0DEC2", secondary: "#B87559", glass: "#14100C", glow: "#634022" },
        { name: "Glacier Slate", primary: "#7AAAD6", hero: "#D2E4F5", secondary: "#9DC4BC", glass: "#0C1118", glow: "#2B4C70" }
    ]

    readonly property var p: palettes[clamp(accentIndex, 0, palettes.length - 1)]

    function withAlpha(hexColor, alpha) {
        const c = Qt.color(hexColor)
        return Qt.rgba(c.r, c.g, c.b, clamp(alpha, 0.0, 1.0))
    }

    // Core accent colors derived cleanly from selected mineral glass palette
    readonly property color accent: p.primary
    readonly property color accentHero: p.hero
    readonly property color accentSecondary: p.secondary
    readonly property color accentGlow: p.glow
    readonly property color accentSoft: withAlpha(p.primary, darkMode ? 0.24 : 0.16)
    readonly property color accentBorder: withAlpha(p.hero, clamp(rimGlow * 0.65, 0.12, 0.68))
    readonly property color accentText: "#FFFFFF"

    // Atmospheric translucent glass surfaces driven by live glassOpacity slider
    readonly property real effGlass: reducedTransparency ? 0.96 : glassOpacity
    readonly property color desktopBg: darkMode ? p.glass : "#E6ECF2"
    readonly property color railBg: reducedTransparency
        ? (darkMode ? p.glass : "#F2F5F8")
        : withAlpha(darkMode ? p.glass : "#FFFFFF", clamp(effGlass * 0.92, 0.42, 0.96))
    readonly property color menuBarBg: "transparent"
    readonly property color menuBarBorder: withAlpha(p.hero, 0.14)

    // Opaque windows prevent covered text and controls bleeding through.
    readonly property color windowBg: darkMode ? p.glass : "#F8FAFC"
    readonly property color sidebarBg: withAlpha(darkMode ? p.glass : "#EEF2F7", clamp(effGlass - 0.16, 0.24, 0.88))
    readonly property color cardBg: darkMode ? withAlpha("#FFFFFF", 0.07) : withAlpha("#FFFFFF", 0.68)
    readonly property color cardBgHover: darkMode ? withAlpha("#FFFFFF", 0.13) : withAlpha("#FFFFFF", 0.88)
    readonly property color controlBg: darkMode ? withAlpha("#FFFFFF", 0.10) : withAlpha("#0F172A", 0.08)
    readonly property color controlBgHover: darkMode ? withAlpha("#FFFFFF", 0.18) : withAlpha("#0F172A", 0.14)

    // Spotlight glassy obsidian pill (matching user's Spotlight reference)
    readonly property color spotlightBg: withAlpha(darkMode ? "#0A0C0E" : "#F5F7FA", clamp(effGlass + 0.18, 0.64, 0.95))
    readonly property color spotlightRim: withAlpha(darkMode ? "#FFFFFF" : "#0F172A", clamp(rimGlow * 0.42, 0.14, 0.45))

    readonly property color dockBg: withAlpha(darkMode ? p.glass : "#FFFFFF", clamp(effGlass * 0.72, 0.30, 0.90))
    readonly property color dockBorder: withAlpha(p.hero, clamp(rimGlow * 0.55, 0.16, 0.55))
    readonly property color specularHighlight: withAlpha(p.hero, clamp(rimGlow * 0.62, 0.18, 0.62))

    readonly property color border: withAlpha(darkMode ? "#FFFFFF" : "#0F172A", darkMode ? 0.14 : 0.11)
    readonly property color borderStrong: withAlpha(darkMode ? p.hero : "#0F172A", darkMode ? 0.28 : 0.20)
    readonly property color shadow: darkMode ? "#99000000" : "#300F172A"

    // Clean editorial typography hierarchy
    readonly property color text: darkMode ? "#F3F6F4" : "#11181C"
    readonly property color textMuted: darkMode ? withAlpha("#E4ECE7", 0.72) : "#475569"
    readonly property color textDim: darkMode ? withAlpha("#C8D4CE", 0.48) : "#64748B"

    // Harmonized semantic status colors
    readonly property color ok: darkMode ? "#6CD4A0" : "#248A3D"
    readonly property color okSoft: withAlpha(ok, 0.18)
    readonly property color warn: darkMode ? "#E8B86A" : "#C96A00"
    readonly property color warnSoft: withAlpha(warn, 0.18)
    readonly property color danger: darkMode ? "#E8716D" : "#D70015"
    readonly property color dangerSoft: withAlpha(danger, 0.18)
    readonly property color vmPurple: darkMode ? "#B69EE8" : "#7D54B5"
    readonly property color vmPurpleSoft: withAlpha(vmPurple, 0.18)

    // Traffic-light window controls
    readonly property color trafficClose: "#FF5F57"
    readonly property color trafficMin: "#FEBC2E"
    readonly property color trafficZoom: "#28C840"
    readonly property color trafficInactive: darkMode ? "#4D5566" : "#CBD5E1"

    // Shell metrics
    readonly property int railWidth: 42
    readonly property int menuBarHeight: 30
    readonly property int dockHeight: 66
    readonly property int titleBarHeight: 44
    readonly property int windowRadius: 18
    readonly property int panelRadius: 16
    readonly property int cardRadius: 14

    readonly property int sp1: 4
    readonly property int sp2: 8
    readonly property int sp3: 12
    readonly property int sp4: 16
    readonly property int sp5: 20
    readonly property int sp6: 24

    readonly property int motionFast: reducedMotion ? 0 : 150
    readonly property int motionNormal: reducedMotion ? 0 : 250
    readonly property int motionSlow: reducedMotion ? 0 : 400

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrains Mono"

    function clamp(value, minVal, maxVal) {
        return Math.max(minVal, Math.min(maxVal, value))
    }
}
