import QtQuick
import org.kde.kirigami as Kirigami

// Two concentric rings: outer = 5-hour limit, inner = weekly limit.
// A negative value means "unknown" and draws only the track.
Canvas {
    id: gauge

    property real outerValue: -1
    property real innerValue: -1
    property bool single: false     // one thicker ring only (outerValue)
    property color outerColor: Kirigami.Theme.highlightColor
    property color innerColor: Kirigami.Theme.highlightColor
    property color trackColor: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g,
                                       Kirigami.Theme.textColor.b, 0.22)

    onOuterValueChanged: requestPaint()
    onInnerValueChanged: requestPaint()
    onOuterColorChanged: requestPaint()
    onInnerColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    function ring(ctx, cx, cy, r, lw, value, color) {
        ctx.lineWidth = lw
        ctx.lineCap = "butt"
        ctx.strokeStyle = trackColor
        ctx.beginPath()
        ctx.arc(cx, cy, r, 0, 2 * Math.PI)
        ctx.stroke()
        if (value > 0) {
            const v = Math.min(value, 100) / 100
            ctx.strokeStyle = color
            ctx.lineCap = "round"
            ctx.beginPath()
            ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + v * 2 * Math.PI)
            ctx.stroke()
        }
    }

    onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        const size = Math.min(width, height)
        if (size <= 0) return
        const cx = width / 2, cy = height / 2
        const lw = Math.max(2, size * (single ? 0.2 : 0.14))
        const rOuter = size / 2 - lw / 2 - 0.5
        const rInner = rOuter - lw * 1.45
        ring(ctx, cx, cy, rOuter, lw, outerValue, outerColor)
        if (!single && rInner > lw / 2)
            ring(ctx, cx, cy, rInner, lw, innerValue, innerColor)
    }
}
