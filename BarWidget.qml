import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BarWidget {
  id: root
  moduleName: "io.github.andreizhvaleuski.asus-notebook-fan-mode"

  readonly property string fanPath: "/sys/devices/platform/asus-nb-wmi/fan_boost_mode"

  // -1 = unknown, 0 = balanced, 1 = turbo, 2 = silent.
  // previewMode lets `omarchy agent look plugin --set previewMode=N` render
  // each visual state without touching the fan mode or waiting for Fn+F5.
  property int previewMode: -1
  readonly property int fileMode: {
    var value = parseInt(String(fanFile.text).trim(), 10)
    if (isNaN(value)) return -1
    return value === 0 || value === 1 || value === 2 ? value : -1
  }
  readonly property int mode: root.previewMode >= 0 ? root.previewMode : root.fileMode

  readonly property bool showLabel: root.setting("showLabel", false)
  readonly property bool labelVisible: root.showLabel && !root.vertical
  readonly property string label: root.labelFor(root.mode)
  readonly property string glyph: root.glyphFor(root.mode)

  readonly property string glassScriptPath:
    decodeURIComponent(String(Qt.resolvedUrl("osd-glass.sh")).replace(/^file:\/\//, ""))

  visible: root.mode >= 0
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property int lastAnnouncedMode: -1

  function close() {
    root.popupOpen = false
  }

  // Ensure Hyprland's blur layer rule exists for the OSD. The script is
  // idempotent and only reloads Hyprland when the toggle file is created, so
  // the per-monitor peers can all call it without repeated reloads. Sync only
  // once a valid fan mode is present, so machines without the attribute are
  // never touched.
  function syncOsdGlass() {
    if (!root.bar || root.previewMode >= 0) return
    var peers = typeof root.bar.moduleWidgets === "function"
      ? root.bar.moduleWidgets(root.moduleName) : [root]
    if (peers.length > 1 && peers[0] !== root) return
    Util.execArgv(["bash", root.glassScriptPath])
  }

  function glyphFor(value) {
    if (value === 2) return "\u{F1472}" // md-fan-speed-1
    if (value === 1) return "\u{F1474}" // md-fan-speed-3
    if (value === 0) return "\u{F1473}" // md-fan-speed-2
    return "\u{F0210}"                  // md-fan, fallback
  }

  function labelFor(value) {
    if (value === 2) return strings.t("mode.silent")
    if (value === 1) return strings.t("mode.turbo")
    if (value === 0) return strings.t("mode.balanced")
    return strings.t("mode.unknown")
  }

  function announce() {
    if (!root.bar || root.previewMode >= 0) return

    // There is one bar widget instance per monitor. Let the first peer do the
    // OSD so a two-monitor setup does not spawn two processes for one change.
    var peers = typeof root.bar.moduleWidgets === "function"
      ? root.bar.moduleWidgets(root.moduleName)
      : [root]
    if (peers.length > 1 && peers[0] !== root) return

    // Read the pair off the new mode rather than off `label` and `glyph`:
    // those bindings are still the previous mode's values inside the change
    // handler, which made the OSD announce the mode the user just left.
    var label = root.labelFor(root.mode)
    var glyph = root.glyphFor(root.mode)

    // Prefer this plugin's own vertical OSD: icon above the label, and much
    // bigger than the stock horizontal osd. summon() returns false when the
    // panel cannot be loaded, so keep the CLI OSD as a fallback.
    if (root.bar.shell && typeof root.bar.shell.summon === "function") {
      var payload = JSON.stringify({ icon: glyph, message: label, duration: 900 })
      if (root.bar.shell.summon(root.moduleName, payload)) return
    }

    osdProc.command = ["omarchy-osd", "-i", glyph, "-m", label, "-d", "900"]
    if (!osdProc.running) osdProc.running = true
  }

  Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  // sysfs_notify() on the kernel side turns a mode change into an inotify
  // event, so this is event-driven: no polling timer while the bar idles.
  WatchedFile {
    id: fanFile
    path: root.fanPath
  }

  Component.onCompleted: Qt.callLater(function() {
    root.lastAnnouncedMode = root.mode
    if (root.mode >= 0) root.syncOsdGlass()
  })

  onModeChanged: {
    if (root.previewMode >= 0) return
    if (root.mode < 0) return
    if (root.lastAnnouncedMode === -1) {
      root.lastAnnouncedMode = root.mode
      root.syncOsdGlass()
      return
    }
    if (root.lastAnnouncedMode === root.mode) return
    root.lastAnnouncedMode = root.mode
    if (!root.popupOpen) root.announce()
  }

  Process {
    id: osdProc
    command: []
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.glyph
    labelText: root.labelVisible ? root.label : ""
    dimmed: root.mode === 2
    active: root.mode === 1
    tooltipText: strings.t("tooltip").arg(root.label)

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.popupOpen = !root.popupOpen
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(260))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(4)

      Text {
        textFormat: Text.PlainText
        text: strings.t("popup.title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Repeater {
        model: [2, 0, 1] // Silent, Balanced, Turbo
        delegate: Rectangle {
          id: modeRow
          required property var modelData
          width: column.width
          height: modeRowContent.implicitHeight + Style.space(16)
          radius: Style.cornerRadius
          color: root.mode === modeRow.modelData
            ? Util.alpha(Commons.Color.accent, 0.14)
            : "transparent"

          Row {
            id: modeRowContent
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.space(10)
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              text: root.glyphFor(modeRow.modelData)
              color: root.mode === modeRow.modelData
                ? Commons.Color.accent
                : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.icon
            }

            Text {
              textFormat: Text.PlainText
              text: root.labelFor(modeRow.modelData)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.body
            }
          }
        }
      }

      Text {
        textFormat: Text.PlainText
        text: strings.t("popup.hint")
        color: Util.alpha(Commons.Color.popups.text, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
