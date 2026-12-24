// Single-pass canvas shadow to avoid stacked translucent shadow bands
// SPDX-License-Identifier: GPL-3.0-only
import QtQuick

Item {
    id: root
    property real shadowRadius: 16
    property real intensity: 1.0
    z: -2

    Canvas {
        id: shadowCanvas
        anchors.fill: parent
        anchors.margins: -32
        antialiasing: true
        renderStrategy: Canvas.Cooperative

        function drawRoundedRect(ctx, x, y, w, h, r) {
            const radius = Math.max(0, Math.min(r, Math.min(w, h) / 2))
            ctx.beginPath()
            ctx.moveTo(x + radius, y)
            ctx.lineTo(x + w - radius, y)
            ctx.quadraticCurveTo(x + w, y, x + w, y + radius)
            ctx.lineTo(x + w, y + h - radius)
            ctx.quadraticCurveTo(x + w, y + h, x + w - radius, y + h)
            ctx.lineTo(x + radius, y + h)
            ctx.quadraticCurveTo(x, y + h, x, y + h - radius)
            ctx.lineTo(x, y + radius)
            ctx.quadraticCurveTo(x, y, x + radius, y)
            ctx.closePath()
        }

        onPaint: {
            const ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            ctx.save()
            ctx.shadowColor = "rgba(0, 0, 0, " + Math.max(0, Math.min(0.42, 0.24 * root.intensity)) + ")"
            ctx.shadowBlur = 24
            ctx.shadowOffsetX = 0
            ctx.shadowOffsetY = 7
            // The solid source shape sits behind the opaque window; only its blur is visible.
            ctx.fillStyle = "rgba(0, 0, 0, 1)"
            drawRoundedRect(ctx, 32, 32, Math.max(0, width - 64), Math.max(0, height - 64), root.shadowRadius)
            ctx.fill()
            ctx.restore()
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    Connections {
        target: root
        function onShadowRadiusChanged() { shadowCanvas.requestPaint() }
        function onIntensityChanged() { shadowCanvas.requestPaint() }
    }
}
