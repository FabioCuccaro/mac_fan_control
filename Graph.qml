import QtQuick
import qs.Commons

// Temperature history (line) over fan speed (filled area), with the mbpfan
// thresholds of the active profile drawn as dashed lines.
Item {
  id: root

  // [{ t: ms since epoch, temp: °C, rpm: average rpm }], oldest first.
  property var history: []
  property real windowMs: 10 * 60 * 1000
  property real now: Date.now()
  property real maxRpm: 6000
  property real lowTemp: 0
  property real highTemp: 0
  property real maxTemp: 0
  property color lineColor: "white"
  property color areaColor: "white"
  property color textColor: "white"
  property color warnColor: "red"
  property string windowLabel: ""
  property string nowLabel: ""

  implicitHeight: Style.space(110)

  onHistoryChanged: canvas.requestPaint()
  onNowChanged: canvas.requestPaint()
  onWidthChanged: canvas.requestPaint()
  onHeightChanged: canvas.requestPaint()
  onLineColorChanged: canvas.requestPaint()
  onMaxTempChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    anchors.fill: parent
    renderTarget: Canvas.Image

    onPaint: {
      var ctx = getContext("2d")
      ctx.reset()
      var w = width, h = height
      var padL = 30, padB = 14, padT = 4
      var pw = w - padL, ph = h - padB - padT
      if (pw <= 0 || ph <= 0) return

      var yMin = 30
      var yMax = Math.max(root.maxTemp > 0 ? root.maxTemp + 4 : 0, 90)
      for (var i = 0; i < root.history.length; i++) yMax = Math.max(yMax, Math.ceil(root.history[i].temp / 10) * 10)
      function yT(v) { return padT + ph * (1 - (Math.min(Math.max(v, yMin), yMax) - yMin) / (yMax - yMin)) }
      function xT(t) { return padL + pw * (1 - (root.now - t) / root.windowMs) }

      ctx.font = Style.font.caption + "px " + Style.font.family
      ctx.textBaseline = "middle"

      // Grid and temperature axis.
      ctx.lineWidth = 1
      ctx.strokeStyle = Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.12)
      ctx.fillStyle = Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.6)
      ctx.textAlign = "right"
      var step = (yMax - yMin) > 60 ? 20 : 10
      for (var g = Math.ceil(yMin / step) * step; g <= yMax; g += step) {
        var gy = Math.round(yT(g)) + 0.5
        ctx.beginPath(); ctx.moveTo(padL, gy); ctx.lineTo(w, gy); ctx.stroke()
        ctx.fillText(g + "°", padL - 4, gy)
      }

      // Profile thresholds.
      ctx.setLineDash([3, 3])
      var marks = [[root.lowTemp, 0.35], [root.highTemp, 0.5], [root.maxTemp, 1]]
      for (var m = 0; m < marks.length; m++) {
        if (marks[m][0] <= 0) continue
        var my = Math.round(yT(marks[m][0])) + 0.5
        ctx.strokeStyle = m === 2 ? root.warnColor : Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, marks[m][1])
        ctx.beginPath(); ctx.moveTo(padL, my); ctx.lineTo(w, my); ctx.stroke()
      }
      ctx.setLineDash([])

      // Time axis labels.
      ctx.fillStyle = Qt.rgba(root.textColor.r, root.textColor.g, root.textColor.b, 0.6)
      ctx.textBaseline = "alphabetic"
      ctx.textAlign = "left"
      ctx.fillText(root.windowLabel, padL, h - 2)
      ctx.textAlign = "right"
      ctx.fillText(root.nowLabel, w, h - 2)

      var pts = []
      for (var k = 0; k < root.history.length; k++) {
        var s = root.history[k]
        if (s.t >= root.now - root.windowMs) pts.push(s)
      }
      if (pts.length < 2) return

      // Fan speed as a filled area along the bottom.
      ctx.beginPath()
      ctx.moveTo(xT(pts[0].t), padT + ph)
      for (var a = 0; a < pts.length; a++)
        ctx.lineTo(xT(pts[a].t), padT + ph * (1 - Math.min(pts[a].rpm / Math.max(root.maxRpm, 1), 1)))
      ctx.lineTo(xT(pts[pts.length - 1].t), padT + ph)
      ctx.closePath()
      ctx.fillStyle = Qt.rgba(root.areaColor.r, root.areaColor.g, root.areaColor.b, 0.18)
      ctx.fill()

      // Temperature line.
      ctx.beginPath()
      for (var p = 0; p < pts.length; p++) {
        var px = xT(pts[p].t), py = yT(pts[p].temp)
        if (p === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py)
      }
      ctx.strokeStyle = root.lineColor
      ctx.lineWidth = 2
      ctx.lineJoin = "round"
      ctx.stroke()
    }
  }
}
