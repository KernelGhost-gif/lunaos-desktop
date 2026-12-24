// macOS-style magnifying dock for LunaOS
// Based on the interaction model from Puru Vijay's macOS Svelte dock.
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import LunaOS

Item {
    id: root

    // Public API kept compatible with DesktopSurface.qml.
    property var activeApps: []
    signal launchApp(string appId)
    signal spotlightRequested()
    signal lockRequested()

    readonly property real baseIconSize: parent ? Theme.clamp(Math.min(parent.width / 22, parent.height / 14), 38, 54) : 48
    readonly property real maximumIconSize: Math.round(baseIconSize * 1.6)
    readonly property real dockBarHeight: Math.round(baseIconSize + 14)
    property real pointerX: -1

    readonly property var apps: [
        { id: "files", title: "Files", icon: "../assets/app-icons/files.svg" },
        { id: "apps", title: "Apps", icon: "../assets/app-icons/apps.svg" },
        { id: "privacy", title: "Privacy", icon: "../assets/app-icons/privacy.svg" },
        { id: "notes", title: "Notes", icon: "../assets/app-icons/notes.svg" },
        { id: "photos", title: "Photos", icon: "../assets/app-icons/photos.svg" },
        { id: "music", title: "Music", icon: "../assets/app-icons/music.svg" },
        { id: "terminal", title: "Terminal", icon: "../assets/app-icons/terminal.svg" },
        { id: "settings", title: "Settings", icon: "../assets/app-icons/settings.svg" },
        { id: "about", title: "About", icon: "../assets/app-icons/about.svg" },
        { id: "__divider__", kind: "divider" },
        { id: "__spotlight__", title: "Search", kind: "utility", icon: "../assets/app-icons/search.svg" },
        { id: "__lock__", title: "Lock", kind: "utility", icon: "../assets/app-icons/lock.svg" }
    ]

    // The app source uses piecewise interpolation: 1x at the edge, 2x
    // directly under the pointer, with progressively smaller neighbours.
    function magnifiedWidth(distance) {
        const d = Math.abs(distance)
        const p1 = 172.8
        const p2 = 276.48
        const p3 = 345.6
        const peak = maximumIconSize
        const middle = baseIconSize * 1.414
        const shoulder = baseIconSize * 1.1

        if (d >= p3)
            return baseIconSize
        if (d >= p2)
            return shoulder + (baseIconSize - shoulder) * ((d - p2) / (p3 - p2))
        if (d >= p1)
            return middle + (shoulder - middle) * ((d - p1) / (p2 - p1))
        return peak + (middle - peak) * (d / p1)
    }

    function updateMagnification() {
        for (let i = 0; i < entryRepeater.count; ++i) {
            const entry = entryRepeater.itemAt(i)
            if (!entry || entry.isDivider)
                continue

            if (pointerX < 0) {
                entry.iconSize = baseIconSize
                continue
            }

            // Measure the live geometry. This avoids a feedback loop between
            // the animated item width and its own centre position.
            const center = entry.mapToItem(root, entry.width / 2, 0).x
            entry.iconSize = magnifiedWidth(pointerX - center)
        }
    }

    width: dockRow.implicitWidth + 28
    height: dockBarHeight + 48
    transformOrigin: Item.Bottom
    scale: parent ? Math.min(1.0, (parent.width - 24) / Math.max(1, width)) : 1.0

    // Soft ambient shadow behind the glass shelf.
    Rectangle {
        anchors.left: dockSurface.left
        anchors.right: dockSurface.right
        anchors.top: dockSurface.top
        anchors.bottom: dockSurface.bottom
        anchors.topMargin: 5
        radius: dockSurface.radius
        color: "#26000000"
        z: -2
    }

    // Frosted-glass shelf. Its height remains fixed while icons magnify upward.
    Rectangle {
        id: dockSurface
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: root.dockBarHeight
        radius: 24
        color: Theme.dockBg
        border.color: Theme.dockBorder
        border.width: 1

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 1
            height: 22
            radius: parent.radius - 1
            color: "transparent"
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.specularHighlight }
                GradientStop { position: 1.0; color: "#00FFFFFF" }
            }
            opacity: Theme.reducedTransparency ? 0.25 : 0.65
        }
    }

    Row {
        id: dockRow
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        height: root.height
        spacing: 4

        Repeater {
            id: entryRepeater
            model: root.apps

            delegate: Item {
                id: slot

                readonly property bool isDivider: modelData.kind === "divider"
                readonly property bool isUtility: modelData.kind === "utility"
                readonly property bool isOpen: !isDivider && !isUtility
                    && root.activeApps.indexOf(modelData.id) >= 0

                property real iconSize: root.baseIconSize
                property real bounceLift: 0
                property bool hovered: false

                width: isDivider ? 13 : iconSize
                height: root.height

                Behavior on iconSize {
                    enabled: !Theme.reducedMotion
                    SpringAnimation {
                        spring: 3.2
                        damping: 0.34
                        mass: 0.72
                        epsilon: 0.2
                    }
                }

                Rectangle {
                    visible: slot.isDivider
                    anchors.centerIn: parent
                    width: 1
                    height: 38
                    radius: 0.5
                    color: Theme.text
                    opacity: 0.24
                }

                AppIcon {
                    id: dockIcon
                    visible: !slot.isDivider
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 10 + slot.bounceLift
                    width: slot.iconSize
                    height: slot.iconSize
                    source: slot.isDivider ? "" : modelData.icon
                    fullArtwork: true
                    scale: tapHandler.pressed ? 0.91 : 1.0
                    Behavior on scale {
                        NumberAnimation {
                            duration: Theme.motionFast
                            easing.type: Easing.OutCubic
                        }
                    }
                }

                // App-running indicator.
                Rectangle {
                    visible: !slot.isDivider && !slot.isUtility
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    width: slot.isOpen ? 4 : 0
                    height: 4
                    radius: 2
                    color: Theme.text
                    opacity: slot.isOpen ? 0.92 : 0
                    Behavior on opacity {
                        NumberAnimation { duration: Theme.motionFast }
                    }
                    Behavior on width {
                        NumberAnimation { duration: Theme.motionFast }
                    }
                }

                // Native tooltip, positioned above the currently scaled icon.
                Rectangle {
                    id: tooltip
                    visible: slot.hovered && !slot.isDivider
                    opacity: visible ? 1 : 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: dockIcon.top
                    anchors.bottomMargin: 10
                    width: tooltipText.implicitWidth + 22
                    height: tooltipText.implicitHeight + 13
                    radius: 8
                    color: Theme.windowBg
                    border.color: Theme.borderStrong
                    border.width: 1
                    z: 10

                    Behavior on opacity {
                        NumberAnimation { duration: Theme.motionFast }
                    }

                    Text {
                        id: tooltipText
                        anchors.centerIn: parent
                        text: slot.isDivider ? "" : modelData.title
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                }

                HoverHandler {
                    id: itemHover
                    cursorShape: slot.isDivider ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onHoveredChanged: slot.hovered = hovered
                }

                TapHandler {
                    id: tapHandler
                    enabled: !slot.isDivider
                    onTapped: {
                        if (slot.isUtility) {
                            if (modelData.id === "__spotlight__")
                                root.spotlightRequested()
                            else if (modelData.id === "__lock__")
                                root.lockRequested()
                            return
                        }

                        bounceAnimation.start()
                        root.launchApp(modelData.id)
                    }
                }

                SequentialAnimation {
                    id: bounceAnimation
                    NumberAnimation {
                        target: slot
                        property: "bounceLift"
                        to: 34
                        duration: 150
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: slot
                        property: "bounceLift"
                        to: 0
                        duration: 260
                        easing.type: Easing.OutBounce
                    }
                }
            }
        }
    }

    // Track the pointer over the complete dock region rather than snapping to
    // the hovered icon. Each neighbour therefore responds continuously.
    HoverHandler {
        id: dockHover
        target: null
        onPointChanged: {
            root.pointerX = point.position.x
            root.updateMagnification()
        }
        onHoveredChanged: {
            if (!hovered) {
                root.pointerX = -1
                root.updateMagnification()
            }
        }
    }

    // Re-measure live icon centres while the pointer is over the dock. This
    // keeps the magnification field smooth as the Row itself expands/contracts.
    Timer {
        interval: 16
        repeat: true
        running: root.pointerX >= 0
        onTriggered: root.updateMagnification()
    }

    Component.onCompleted: updateMagnification()
}
