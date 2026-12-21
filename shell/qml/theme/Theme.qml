// LunaOS Theme Singleton — calm, refined macOS-inspired glass palette
// SPDX-License-Identifier: GPL-3.0-only
pragma Singleton
import QtQuick

QtObject {
    id: theme

    property bool darkMode: true
    property int accentIndex: 0
    property bool reducedTransparency: false
    property bool reducedMotion: false

    // Spotlight preferences are supplied by LunaState and are user-configurable.
    property int spotlightStyleIndex: 0
    property int spotlightWidthIndex: 1
    property bool spotlightSuggestions: true

    // Translucent Liquid Glass surfaces (latest macOS crystal style)
    readonly property color desktopBg: darkMode ? "#07132D" : "#DCE6F5"
    readonly property color menuBarBg: reducedTransparency
        ? (darkMode ? "#131926" : "#F5F7FB")
        : (darkMode ? "#2E09132B" : "#44FFFFFF")
    readonly property color menuBarBorder: darkMode ? "#1EFFFFFF" : "#180F172A"

    readonly property color windowBg: reducedTransparency
        ? (darkMode ? "#181D2B" : "#F8FAFC")
        : (darkMode ? "#CC141B2D" : "#DAFFFFFF")
    readonly property color sidebarBg: reducedTransparency
        ? (darkMode ? "#131826" : "#EDF2F9")
        : (darkMode ? "#660E1528" : "#80FFFFFF")
    readonly property color cardBg: darkMode ? "#18FFFFFF" : "#B8FFFFFF"
    readonly property color cardBgHover: darkMode ? "#26FFFFFF" : "#DCFFFFFF"
    readonly property color controlBg: darkMode ? "#22FFFFFF" : "#140F172A"
    readonly property color controlBgHover: darkMode ? "#32FFFFFF" : "#220F172A"

    readonly property color dockBg: reducedTransparency
        ? (darkMode ? "#1A2133" : "#EDF2F8")
        : (darkMode ? "#4D121E3A" : "#66FFFFFF")
    readonly property color dockBorder: darkMode ? "#52FFFFFF" : "#99FFFFFF"
    readonly property color specularHighlight: darkMode ? "#5EFFFFFF" : "#DDF5FBFF"

    readonly property color border: darkMode ? "#26FFFFFF" : "#1E0F172A"
    readonly property color borderStrong: darkMode ? "#42FFFFFF" : "#300F172A"
    readonly property color shadow: darkMode ? "#99000000" : "#300F172A"

    // Clean, calm typography hierarchy
    readonly property color text: darkMode ? "#F8FAFC" : "#0F172A"
    readonly property color textMuted: darkMode ? "#B6C0D2" : "#475569"
    readonly property color textDim: darkMode ? "#828DA3" : "#64748B"

    // Six restrained semantic accents; one accent is used at a time.
    readonly property color accent: ["#0A84FF", "#32ADE6", "#5E5CE6", "#30D158", "#FF6482", "#FFB340"][clamp(accentIndex, 0, 5)]
    readonly property color accentSoft: ["#380A84FF", "#3432ADE6", "#385E5CE6", "#3430D158", "#34FF6482", "#34FFB340"][clamp(accentIndex, 0, 5)]
    readonly property color accentText: "#FFFFFF"

    // Spotlight's Frost, Aurora and Slate surfaces stay quiet behind content.
    readonly property int spotlightWidth: [840, 1040, 1240][clamp(spotlightWidthIndex, 0, 2)]
    readonly property color spotlightSurface: reducedTransparency
        ? (darkMode ? "#F0181A1F" : "#F4F7F8FA")
        : spotlightStyleIndex === 1
            ? (darkMode ? "#E91B1C2A" : "#EAF4F6FF")
            : spotlightStyleIndex === 2
                ? (darkMode ? "#E8202227" : "#EAF3F5F7")
                : (darkMode ? "#E91D1E22" : "#EAF8FAFC")
    readonly property color spotlightSearchSurface: reducedTransparency
        ? (darkMode ? "#F008090B" : "#F7FAFBFD")
        : (darkMode ? "#F008090B" : "#F1FFFFFF")
    readonly property color spotlightBorder: darkMode ? "#55FFFFFF" : "#B8FFFFFF"
    readonly property color spotlightKeyText: darkMode ? "#99FFFFFF" : "#80717B8A"
    readonly property color spotlightRowHover: darkMode ? "#24FFFFFF" : "#300F172A"
    readonly property color spotlightAccentGlow: Qt.rgba(accent.r, accent.g, accent.b, spotlightStyleIndex === 2 ? 0.055 : 0.13)
    readonly property color spotlightAuroraGlow: spotlightStyleIndex === 1
        ? (darkMode ? "#285E5CE6" : "#205E5CE6")
        : "#00000000"
    readonly property color spotlightSheen: darkMode ? "#27FFFFFF" : "#BFFFFFFF"

    // Quiet semantic accents
    readonly property color ok: darkMode ? "#30D158" : "#248A3D"
    readonly property color okSoft: darkMode ? "#2430D158" : "#1F248A3D"
    readonly property color warn: darkMode ? "#FF9F0A" : "#C96A00"
    readonly property color warnSoft: darkMode ? "#26FF9F0A" : "#1FFF9F0A"
    readonly property color danger: darkMode ? "#FF453A" : "#D70015"
    readonly property color dangerSoft: darkMode ? "#24FF453A" : "#1DD70015"
    readonly property color vmPurple: darkMode ? "#BF5AF2" : "#8944AB"
    readonly property color vmPurpleSoft: darkMode ? "#24BF5AF2" : "#1F8944AB"

    // Classic traffic-light window controls
    readonly property color trafficClose: "#FF5F57"
    readonly property color trafficMin: "#FEBC2E"
    readonly property color trafficZoom: "#28C840"
    readonly property color trafficInactive: darkMode ? "#4D5566" : "#CBD5E1"

    // Latest macOS rounded geometry
    readonly property int menuBarHeight: 32
    readonly property int dockHeight: 76
    readonly property int titleBarHeight: 46
    readonly property int windowRadius: 22
    readonly property int panelRadius: 16
    readonly property int cardRadius: 14

    readonly property int sp1: 4
    readonly property int sp2: 8
    readonly property int sp3: 12
    readonly property int sp4: 16
    readonly property int sp5: 20
    readonly property int sp6: 24

    readonly property int motionFast: reducedMotion ? 0 : 150
    readonly property int motionNormal: reducedMotion ? 0 : 260
    readonly property int motionSlow: reducedMotion ? 0 : 420

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrains Mono"

    function clamp(value, minVal, maxVal) {
        return Math.max(minVal, Math.min(maxVal, value))
    }
}
