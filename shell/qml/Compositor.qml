// LunaOS Wayland Compositor Root
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import QtQuick.Window
import QtWayland.Compositor
import QtWayland.Compositor.XdgShell
import LunaOS

WaylandCompositor {
    id: compositor
    socketName: waylandSocketName

    // WaylandCompositor owns its defaultSeat; use that compositor-managed seat
    // instead of trying to instantiate the uncreatable WaylandSeat wrapper.
    Component.onCompleted: {
        if (!compositor.defaultSeat) {
            console.error("LunaOS compositor has no default Wayland seat")
        }
    }

    XdgShell {
        onToplevelCreated: (xdgToplevel, xdgSurface) => {
            windows.addWindow(xdgSurface, xdgToplevel)
        }
        onPopupCreated: (popup, xdgSurface) => {
            windows.addWindow(xdgSurface, popup)
        }
    }

    XdgDecorationManagerV1 {
        preferredMode: XdgToplevel.ServerSideDecoration
    }

    WaylandOutput {
        scaleFactor: 1
        automaticFrameCallback: true

        Window {
            id: rootWindow
            visible: true
            visibility: Window.FullScreen
            x: 0
            y: 0
            width: Screen.width > 0 ? Screen.width : 1280
            height: Screen.height > 0 ? Screen.height : 800
            color: Theme.desktopBg
            flags: Qt.FramelessWindowHint | Qt.Window

            HoverHandler {
                target: null
                cursorShape: Qt.ArrowCursor
            }

            Binding { target: Theme; property: "darkMode"; value: luna.darkMode }
            Binding { target: Theme; property: "accentIndex"; value: luna.accentIndex }
            Binding { target: Theme; property: "glassOpacity"; value: luna.glassOpacity }
            Binding { target: Theme; property: "rimGlow"; value: luna.rimGlow }
            Binding { target: Theme; property: "reducedTransparency"; value: luna.reducedTransparency }
            Binding { target: Theme; property: "reducedMotion"; value: luna.reducedMotion }

            DesktopSurface {
                id: desktop
                anchors.fill: parent
                externalWindowModel: windows
                opacity: luna.desktopReady && !accounts.locked ? 1 : 0
                enabled: luna.desktopReady && !accounts.locked
                Behavior on opacity {
                    NumberAnimation { duration: Theme.motionSlow; easing.type: Easing.OutCubic }
                }
            }

            LockScreen {
                anchors.fill: parent
                z: 4000
                visible: luna.desktopReady && (accounts.locked || opacity > 0.01)
                opacity: luna.desktopReady && accounts.locked ? 1 : 0
                Behavior on opacity {
                    NumberAnimation { duration: Theme.motionNormal; easing.type: Easing.OutCubic }
                }
            }

            BootSplash {
                anchors.fill: parent
                z: 5000
                running: !luna.desktopReady
                message: luna.bootMessage
            }
        }
    }
}
