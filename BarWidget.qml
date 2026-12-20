import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.fabiocuccaro.mac-fan-control"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string dir: Qt.resolvedUrl(".").toString().replace("file://", "")
  readonly property string readCmd: dir + "bin/fans-read"
  readonly property string setupCmd: dir + "bin/setup"
  readonly property string helperPath: "/usr/local/bin/omarchy-mbpfan-profile"

  // Last reading.
  property var fans: []
  property real cpuTemp: 0
  property int lowTemp: 0
  property int highTemp: 0
  property int maxTemp: 0
  property string profile: ""
  property string service: "unknown"
  property bool installed: true
  property bool helper: true
  property bool loaded: false

  // UI state.
  property bool popupOpen: false
  property bool busy: false
  property bool failed: false

  // Temperature / speed history for the graph.
  property var history: []
  readonly property real windowMs: 10 * 60 * 1000
  property real now: Date.now()

  readonly property bool running: service === "active"
  readonly property bool fullSpeed: profile === "max"
  readonly property bool ready: installed && helper
  readonly property real avgRpm: {
    if (fans.length === 0) return 0
    var s = 0
    for (var i = 0; i < fans.length; i++) s += fans[i].rpm
    return s / fans.length
  }
  readonly property real topRpm: fans.length > 0 ? fans[0].max : 6000
  // The Max profile sets max_temp to 30 °C to pin the fans, so it says nothing
  // about how hot the CPU really is: fall back to a fixed 90 °C there too.
  readonly property bool hot: maxTemp > 0 && !fullSpeed ? cpuTemp >= maxTemp - 3 : cpuTemp >= 90

  // Shell contract for bar widgets: lets `omarchy-shell shell summon|hide|toggle`
  // (and hotkeys bound to them) open and close the popup.
  readonly property bool opened: popupOpen
  function open() { popupOpen = true }
  function close() { popupOpen = false }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  function apply(text) {
    var d
    try { d = JSON.parse(text) } catch (e) { return }
    if (!d || !Array.isArray(d.fans)) return
    fans = d.fans.slice(0, 4).map(function(f) {
      return { label: String(f.label || "").trim(), rpm: Number(f.rpm) || 0, min: Number(f.min) || 0, max: Number(f.max) || 0 }
    })
    cpuTemp = Number(d.temp) || 0
    lowTemp = Number(d.low) || 0
    highTemp = Number(d.high) || 0
    maxTemp = Number(d.maxTemp) || 0
    profile = String(d.profile || "")
    service = String(d.service || "unknown")
    installed = d.installed === true
    helper = d.helper === true
    loaded = true

    var t = Date.now()
    var h = history.filter(function(s) { return s.t >= t - windowMs })
    h.push({ t: t, temp: cpuTemp, rpm: avgRpm })
    history = h
    now = t
  }

  Process {
    id: reader
    command: [root.readCmd]
    stdout: StdioCollector { onStreamFinished: root.apply(text) }
  }

  Process {
    id: setter
    stdout: StdioCollector {}
    onExited: function(exitCode) {
      root.failed = exitCode !== 0
      root.busy = false
      reader.running = true
    }
  }

  function setProfile(name) {
    if (busy || (name !== "quiet" && name !== "auto" && name !== "cool" && name !== "max")) return
    busy = true
    failed = false
    setter.command = ["sudo", "-n", helperPath, name]
    setter.running = true
  }

  function runSetup() {
    root.bar.run("omarchy-launch-floating-terminal-with-presentation '" + setupCmd + "'")
    close()
  }

  Timer {
    interval: 3000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: if (!reader.running) reader.running = true
  }

  onPopupOpenChanged: if (popupOpen && !reader.running) reader.running = true

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.vertical ? "\u{F0210}" : "\u{F0210} " + (root.loaded ? Math.round(root.avgRpm) : "–")
    active: root.hot || !root.running
    tooltipText: root.loaded
      ? strings.t("tooltip").arg(Commons.I18n.formatNumber(root.cpuTemp, 0)).arg(Math.round(root.avgRpm))
      : ""
    onPressed: function(mouseButton) { root.popupOpen = !root.popupOpen }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(300))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(8)

      Text {
        textFormat: Text.PlainText
        text: strings.t("title") + "  ·  " + strings.t("cpu").arg(Commons.I18n.formatNumber(root.cpuTemp, 0))
        color: root.hot ? Commons.Color.urgent : Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Graph {
        visible: root.ready
        width: parent.width
        history: root.history
        now: root.now
        windowMs: root.windowMs
        maxRpm: root.topRpm
        lowTemp: root.running && !root.fullSpeed ? root.lowTemp : 0
        highTemp: root.running && !root.fullSpeed ? root.highTemp : 0
        maxTemp: root.running && !root.fullSpeed ? root.maxTemp : 0
        lineColor: Commons.Color.accent
        areaColor: Commons.Color.popups.text
        textColor: Commons.Color.popups.text
        warnColor: Commons.Color.urgent
        windowLabel: strings.t("window")
        nowLabel: strings.t("now")
      }

      Repeater {
        model: root.fans
        delegate: Row {
          required property var modelData
          required property int index
          width: column.width
          Text {
            width: parent.width / 2
            textFormat: Text.PlainText
            text: modelData.label !== "" ? modelData.label : strings.t("fan").arg(index + 1)
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }
          Text {
            width: parent.width / 2
            horizontalAlignment: Text.AlignRight
            textFormat: Text.PlainText
            text: strings.t("rpm").arg(Commons.I18n.formatNumber(modelData.rpm, 0))
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }
      }

      // Not set up yet: one button does everything.
      Text {
        visible: !root.ready
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: !root.installed ? strings.t("needInstall") : strings.t("needHelper")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
      Rectangle {
        visible: !root.ready
        width: parent.width
        height: Style.space(30)
        radius: Style.space(6)
        color: setupArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent"
        border.width: 1
        border.color: Commons.Color.popups.text
        Text {
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: strings.t("setup")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
        MouseArea { id: setupArea; anchors.fill: parent; hoverEnabled: true; onClicked: root.runSetup() }
      }

      Text {
        visible: root.ready && !root.running
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: strings.t("stopped")
        color: Commons.Color.urgent
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
      Text {
        visible: root.failed
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: strings.t("failed")
        color: Commons.Color.urgent
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
      }

      Row {
        id: profiles
        visible: root.ready
        width: parent.width
        spacing: Style.space(6)
        Repeater {
          model: ["quiet", "auto", "cool", "max"]
          delegate: Rectangle {
            required property string modelData
            readonly property bool selected: root.profile === modelData
            width: (profiles.width - 3 * profiles.spacing) / 4
            height: Style.space(30)
            radius: Style.space(6)
            opacity: root.busy ? 0.6 : 1
            color: selected ? Commons.Color.popups.text : (area.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : "transparent")
            border.width: 1
            border.color: Commons.Color.popups.text
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: strings.t(modelData)
              color: selected ? Commons.Color.popups.background : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.setProfile(modelData) }
          }
        }
      }

      Text {
        visible: root.ready && root.running && (root.fullSpeed || root.lowTemp > 0)
        width: parent.width
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        text: root.fullSpeed ? strings.t("curveMax") : strings.t("curve").arg(root.lowTemp).arg(root.highTemp).arg(root.maxTemp)
        color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, 0.6)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
