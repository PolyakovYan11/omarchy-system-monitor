pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons

Scope {
  id: root
  property var shell: null
  property var metrics: ({})
  property bool shown: true
  property var cpuHistory: []
  property var memoryHistory: []
  function record(data) {
    if (typeof data.cpu === "number") cpuHistory = cpuHistory.concat([Math.max(0, Math.min(100, data.cpu))]).slice(-120)
    if (typeof data.memPercent === "number") memoryHistory = memoryHistory.concat([Math.max(0, Math.min(100, data.memPercent))]).slice(-120)
  }
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  function number(value, decimals) { return Commons.I18n.formatNumber(value, decimals || 0) }
  function percent(value) { return typeof value === "number" ? number(value) + "%" : "—" }
  Component.onCompleted: collector.running = true
  Process {
    id: collector
    command: ["python3", "-u", decodeURIComponent(String(Qt.resolvedUrl("monitor.py")).replace(/^file:\/\//, ""))]
    stdout: SplitParser { onRead: line => {
      if (line.length > 4096) return
      try { const data = JSON.parse(line); root.metrics = data; root.record(data) } catch (e) { console.warn("System Monitor: invalid sample") }
    } }
    onRunningChanged: if (!running) restart.start()
  }
  Timer { id: restart; interval: 5000; onTriggered: collector.running = true }
  Commons.ShellIpc {
    target: "systemMonitor"
    function toggle(): void { root.shown = !root.shown }
    function status(): string { return JSON.stringify({shown: root.shown, metrics: root.metrics}) }
  }
  Variants {
    model: Quickshell.screens.length ? [Quickshell.screens[0]] : []
    PanelWindow {
      required property var modelData
      screen: modelData
      visible: root.shown
      implicitWidth: Math.min(420, modelData.width - 48)
      implicitHeight: card.implicitHeight
      anchors.bottom: true
      anchors.left: true
      margins.bottom: 28
      margins.left: 24
      exclusionMode: ExclusionMode.Ignore
      color: "transparent"
      mask: Region {}
      WlrLayershell.layer: WlrLayer.Bottom
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
      WlrLayershell.namespace: "local-system-monitor"
      Rectangle {
        id: card
        anchors.fill: parent
        implicitHeight: content.implicitHeight + 40
        radius: Commons.Style.cornerRadius
        color: Commons.Color.popups.background
        border.color: Commons.Color.popups.border
        border.width: 1
        Rectangle { x: 0; y: 22; width: 3; height: 38; radius: 1; color: Commons.Color.accent }
        ColumnLayout {
          id: content
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: 20
          spacing: 14
          RowLayout {
            Layout.fillWidth: true
            ColumnLayout {
              spacing: 2
              Text { text: strings.t("title"); textFormat: Text.PlainText; color: Commons.Color.popups.text; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.title; font.bold: true; font.letterSpacing: 1.4 }
              Text { text: strings.t("subtitle"); textFormat: Text.PlainText; color: Commons.Color.muted; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall; font.letterSpacing: 0.6 }
            }
            Item { Layout.fillWidth: true }
            Rectangle {
              implicitWidth: liveLabel.implicitWidth + 18; implicitHeight: 25; radius: 4
              color: "transparent"; border.color: Commons.Color.accent
              Text { id: liveLabel; anchors.centerIn: parent; text: "●  LIVE"; textFormat: Text.PlainText; color: Commons.Color.accent; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall; font.bold: true }
            }
          }
          Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Commons.Color.popups.border }
          GraphMetric { label: strings.t("cpu"); value: root.percent(root.metrics.cpu); history: root.cpuHistory }
          GraphMetric { label: strings.t("memory"); value: typeof root.metrics.memUsed === "number" ? root.number(root.metrics.memUsed, 1) + " / " + root.number(root.metrics.memTotal, 1) + " GiB" : "—"; history: root.memoryHistory }
          Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Commons.Color.popups.border }
          RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Stat { Layout.fillWidth: true; label: strings.t("temperature"); value: typeof root.metrics.temp === "number" ? root.number(root.metrics.temp) + " °C" : "—" }
            Stat { Layout.fillWidth: true; label: strings.t("battery"); value: root.percent(root.metrics.battery) + (root.metrics.charging ? " ↗" : ""); visible: root.metrics.battery !== null && root.metrics.battery !== undefined }
          }
          ColumnLayout {
            Layout.fillWidth: true
            visible: !!root.metrics.batteryCharge
            spacing: 5

            Text {
              text: strings.t("chargeReadings").toUpperCase()
              textFormat: Text.PlainText
              color: Commons.Color.muted
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.bodySmall
              font.letterSpacing: 0.5
            }
            RowLayout {
              Layout.fillWidth: true
              spacing: 12

              ChargeReading {
                reading: root.metrics.batteryCharge?.voltage
                unitFormat: strings.t("volts")
              }
              ChargeReading {
                reading: root.metrics.batteryCharge?.current
                unitFormat: strings.t("amps")
              }
              ChargeReading {
                reading: root.metrics.batteryCharge?.power
                unitFormat: strings.t("watts")
              }
            }
          }
          InfoRow { label: strings.t("disk"); value: typeof root.metrics.diskFree === "number" ? strings.t("free").arg(root.number(root.metrics.diskFree, 1)) : "—" }
          InfoRow { label: strings.t("uptime"); value: typeof root.metrics.uptimeMinutes === "number" ? strings.t("hours").arg(root.number(Math.floor(root.metrics.uptimeMinutes / 60))).arg(root.number(root.metrics.uptimeMinutes % 60)) : "—" }
        }
      }
    }
  }
  component ChargeReading: Text {
    property var reading
    property string unitFormat

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    text: typeof reading === "number" ? unitFormat.arg(root.number(reading, 2)) : "—"
    textFormat: Text.PlainText
    elide: Text.ElideRight
    color: Commons.Color.popups.text
    font.family: Commons.Style.font.family
    font.pixelSize: Commons.Style.font.body
    font.bold: true
  }
  component InfoRow: RowLayout {
    property string label: ""
    property string value: ""
    Layout.fillWidth: true
    Text { text: parent.label; textFormat: Text.PlainText; color: Commons.Color.muted; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall }
    Item { Layout.fillWidth: true }
    Text { text: parent.value; textFormat: Text.PlainText; color: Commons.Color.popups.text; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall }
  }
  component Stat: ColumnLayout {
    property string label: ""
    property string value: ""
    spacing: 4
    Text { text: parent.label.toUpperCase(); textFormat: Text.PlainText; color: Commons.Color.muted; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall; font.letterSpacing: 0.5 }
    Text { text: parent.value; textFormat: Text.PlainText; color: Commons.Color.popups.text; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.subtitle; font.bold: true }
  }
  component GraphMetric: ColumnLayout {
    id: graphMetric
    property string label: ""
    property string value: ""
    property var history: []
    Layout.fillWidth: true
    spacing: 7
    RowLayout {
      Layout.fillWidth: true
      Text { text: graphMetric.label.toUpperCase(); textFormat: Text.PlainText; color: Commons.Color.muted; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.bodySmall; font.letterSpacing: 0.5 }
      Item { Layout.fillWidth: true }
      Text { text: graphMetric.value; textFormat: Text.PlainText; color: Commons.Color.popups.text; font.family: Commons.Style.font.family; font.pixelSize: Commons.Style.font.body; font.bold: true }
    }
    Canvas {
      id: chart
      Layout.fillWidth: true
      implicitHeight: 50
      property var points: graphMetric.history
      property var previousPoints: []
      property var lastPoints: []
      property real transition: 1
      property color accent: Commons.Color.accent
      property color gridColor: Commons.Color.popups.border
      onPointsChanged: {
        previousPoints = lastPoints
        lastPoints = points
        if (previousPoints.length >= 2 && points.length >= 2 && !Commons.Style.reduceMotion) {
          graphTransition.restart()
        } else {
          transition = 1
          requestPaint()
        }
      }
      onTransitionChanged: requestPaint()
      onAccentChanged: requestPaint()
      onGridColorChanged: requestPaint()
      onWidthChanged: requestPaint()
      NumberAnimation {
        id: graphTransition
        target: chart
        property: "transition"
        from: 0
        to: 1
        duration: Commons.Style.duration(220)
        easing.type: Easing.OutCubic
      }
      onPaint: {
        const ctx = getContext("2d")
        ctx.reset()
        ctx.strokeStyle = gridColor
        ctx.lineWidth = 1
        for (let i = 0; i <= 2; i++) { const y = 1 + i * (height - 2) / 2; ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(width, y); ctx.stroke() }
        for (let i = 0; i <= 8; i++) { const x = i * width / 8; ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, height); ctx.stroke() }
        if (points.length < 2) return
        const step = width / 119
        const start = width - (points.length - 1) * step
        ctx.strokeStyle = accent
        ctx.lineWidth = 2
        ctx.beginPath()
        for (let i = 0; i < points.length; i++) {
          const x = start + i * step
          const previousIndex = i + previousPoints.length - points.length
          const oldValue = previousIndex >= 0 ? previousPoints[previousIndex] : points[i]
          const value = oldValue + (points[i] - oldValue) * transition
          const y = height - 2 - value / 100 * (height - 4)
          if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
        }
        ctx.stroke()
      }
    }
  }
}
