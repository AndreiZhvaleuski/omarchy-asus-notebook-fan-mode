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
  readonly property string statePath: "/var/lib/asus-fan-mode-persist/mode"
  readonly property string persistService: "asus-fan-mode-persist.service"
  readonly property string saveService: "asus-fan-mode-persist-save.service"
  readonly property string watchUnit: "asus-fan-mode-persist-watch.path"

  // -1 = unknown, 0 = normal, 1 = overboost, 2 = silent.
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
  readonly property string pluginDir:
    decodeURIComponent(String(Qt.resolvedUrl(".")).replace(/^file:\/\//, "")).replace(/\/+$/, "")
  readonly property string installerPath: root.pluginDir + "/scripts/install-persist.sh"
  readonly property string uninstallerPath: root.pluginDir + "/scripts/uninstall-persist.sh"

  visible: root.mode >= 0
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  property bool popupOpen: false
  property int lastAnnouncedMode: -1
  property bool modeSaveSettling: false

  // Persistence status, read-only: systemctl exit codes and the saved-state
  // file. Unknown until a query actually succeeds, so we never claim Off/On
  // when systemctl is unavailable.
  property bool mainEnabledKnown: false
  property bool mainEnabled: false
  property bool watchEnabledKnown: false
  property bool watchEnabled: false
  property bool mainActiveKnown: false
  property bool mainActive: false
  property bool watchActiveKnown: false
  property bool watchActive: false
  property bool saveFailedKnown: false
  property bool saveFailed: false
  property int savedMode: -1
  property bool installerAvailable: false
  property bool installerAvailableKnown: false
  property bool uninstallerAvailable: false
  property bool uninstallerAvailableKnown: false
  property bool mainEnabledRefreshPending: false
  property bool watchEnabledRefreshPending: false
  property bool mainActiveRefreshPending: false
  property bool watchActiveRefreshPending: false
  property bool saveFailedRefreshPending: false
  property bool installerRefreshPending: false
  property bool uninstallerRefreshPending: false

  readonly property bool persistenceEnabledKnown: root.mainEnabledKnown && root.watchEnabledKnown
  readonly property bool persistenceEnabled: root.mainEnabled && root.watchEnabled
  readonly property bool persistenceInstalled: root.mainEnabled || root.watchEnabled
  readonly property bool persistenceActiveKnown: root.mainActiveKnown && root.watchActiveKnown
  readonly property bool persistenceActive: root.mainActive && root.watchActive

  readonly property string persistenceStatus: {
    if (!root.persistenceEnabledKnown) return "unknown"
    if (!root.mainEnabled && !root.watchEnabled) return "off"
    if (!root.mainEnabled || !root.watchEnabled) return "attention"
    if (!root.persistenceActiveKnown) return "unknown"
    if (!root.persistenceActive) return "attention"
    if (!root.saveFailedKnown) return "unknown"
    if (root.saveFailed) return "attention"
    if (root.mode >= 0 && root.savedMode !== root.mode && !root.modeSaveSettling) return "attention"
    return "on"
  }

  readonly property color persistenceStatusColor: {
    if (root.persistenceStatus === "on") return Commons.Color.accent
    if (root.persistenceStatus === "attention") return Commons.Color.warning
    return Util.alpha(Commons.Color.popups.text, 0.7)
  }

  readonly property string persistenceStatusText: {
    if (root.persistenceStatus === "off") return strings.t("popup.persistence.off")
    if (root.persistenceStatus === "on") return strings.t("popup.persistence.on")
    if (root.persistenceStatus === "attention") return strings.t("popup.persistence.needsAttention")
    return strings.t("popup.persistence.unknown")
  }

  readonly property string persistenceDetailText: {
    if (root.persistenceStatus === "off") return strings.t("popup.persistence.offDetail")
    if (root.persistenceStatus === "attention") {
      if (root.mainEnabled !== root.watchEnabled)
        return strings.t("popup.persistence.incomplete")
      if (root.persistenceActiveKnown && !root.persistenceActive)
        return strings.t("popup.persistence.inactive")
      if (root.mode >= 0 && root.savedMode !== root.mode && !root.modeSaveSettling)
        return strings.t("popup.persistence.notSaved")
      if (root.saveFailedKnown && root.saveFailed)
        return strings.t("popup.persistence.saveFailed")
    }
    return ""
  }

  function close() {
    root.popupOpen = false
  }

  function updateSavedMode(raw) {
    var value = (raw === null || raw === undefined ? "" : String(raw)).trim()
    if (value === "0") root.savedMode = 0
    else if (value === "1") root.savedMode = 1
    else if (value === "2") root.savedMode = 2
    else root.savedMode = -1
  }

  function refreshMainEnabled() {
    if (mainEnabledProc.running) root.mainEnabledRefreshPending = true
    else mainEnabledProc.running = true
  }

  function refreshWatchEnabled() {
    if (watchEnabledProc.running) root.watchEnabledRefreshPending = true
    else watchEnabledProc.running = true
  }

  function refreshMainActive() {
    if (mainActiveProc.running) root.mainActiveRefreshPending = true
    else mainActiveProc.running = true
  }

  function refreshWatchActive() {
    if (watchActiveProc.running) root.watchActiveRefreshPending = true
    else watchActiveProc.running = true
  }

  function refreshSaveFailed() {
    if (saveFailedProc.running) root.saveFailedRefreshPending = true
    else saveFailedProc.running = true
  }

  function refreshPersistenceStatus() {
    root.refreshMainEnabled()
    root.refreshWatchEnabled()
    root.refreshMainActive()
    root.refreshWatchActive()
    root.refreshSaveFailed()
  }

  function recheckPersistence() {
    root.refreshPersistenceStatus()
    stateFile.reload()
  }

  function refreshInstaller() {
    if (installerProc.running) root.installerRefreshPending = true
    else installerProc.running = true
  }

  function refreshUninstaller() {
    if (uninstallerProc.running) root.uninstallerRefreshPending = true
    else uninstallerProc.running = true
  }

  function launchInstaller() {
    if (!root.installerAvailable) return
    var command = "cd " + Util.shellQuote(root.pluginDir) + " && ./scripts/install-persist.sh"
    Util.execArgv(["omarchy-launch-floating-terminal-with-presentation", command])
  }

  function launchUninstaller() {
    if (!root.uninstallerAvailable) return
    var command = "cd " + Util.shellQuote(root.pluginDir) + " && ./scripts/uninstall-persist.sh"
    Util.execArgv(["omarchy-launch-floating-terminal-with-presentation", command])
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
    if (value === 1) return strings.t("mode.overboost")
    if (value === 0) return strings.t("mode.normal")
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
    root.refreshPersistenceStatus()
    stateFile.reload()
    root.refreshInstaller()
    root.refreshUninstaller()
  })

  onPopupOpenChanged: if (root.popupOpen) {
    root.refreshPersistenceStatus()
    stateFile.reload()
    root.refreshInstaller()
    root.refreshUninstaller()
  }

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
    // The path-triggered save unit and the watched state file need a moment to
    // catch up after a mode change. Hold the mismatch check during that window
    // so the popup does not flash "Needs attention" before the save lands.
    root.modeSaveSettling = true
    saveSettleTimer.restart()
    if (!root.popupOpen) root.announce()
  }

  Timer {
    id: saveSettleTimer
    interval: 2000
    repeat: false
    onTriggered: {
      root.modeSaveSettling = false
      if (root.popupOpen) {
        root.refreshPersistenceStatus()
        stateFile.reload()
      }
    }
  }

  Process {
    id: osdProc
    command: []
  }

  FileView {
    id: stateFile
    path: root.statePath
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.updateSavedMode(text())
    onLoadFailed: root.savedMode = -1
  }

  Process {
    id: mainEnabledProc
    command: ["/usr/bin/systemctl", "is-enabled", "--quiet", root.persistService]
    onExited: function(exitCode, exitStatus) {
      if (exitStatus === 0) {
        root.mainEnabledKnown = true
        root.mainEnabled = exitCode === 0
      } else {
        root.mainEnabledKnown = false
      }
      if (root.mainEnabledRefreshPending) {
        root.mainEnabledRefreshPending = false
        Qt.callLater(root.refreshMainEnabled)
      }
    }
  }

  Process {
    id: watchEnabledProc
    command: ["/usr/bin/systemctl", "is-enabled", "--quiet", root.watchUnit]
    onExited: function(exitCode, exitStatus) {
      if (exitStatus === 0) {
        root.watchEnabledKnown = true
        root.watchEnabled = exitCode === 0
      } else {
        root.watchEnabledKnown = false
      }
      if (root.watchEnabledRefreshPending) {
        root.watchEnabledRefreshPending = false
        Qt.callLater(root.refreshWatchEnabled)
      }
    }
  }

  Process {
    id: mainActiveProc
    command: ["/usr/bin/systemctl", "is-active", "--quiet", root.persistService]
    onExited: function(exitCode, exitStatus) {
      if (exitStatus === 0) {
        root.mainActiveKnown = true
        root.mainActive = exitCode === 0
      } else {
        root.mainActiveKnown = false
      }
      if (root.mainActiveRefreshPending) {
        root.mainActiveRefreshPending = false
        Qt.callLater(root.refreshMainActive)
      }
    }
  }

  Process {
    id: watchActiveProc
    command: ["/usr/bin/systemctl", "is-active", "--quiet", root.watchUnit]
    onExited: function(exitCode, exitStatus) {
      if (exitStatus === 0) {
        root.watchActiveKnown = true
        root.watchActive = exitCode === 0
      } else {
        root.watchActiveKnown = false
      }
      if (root.watchActiveRefreshPending) {
        root.watchActiveRefreshPending = false
        Qt.callLater(root.refreshWatchActive)
      }
    }
  }

  Process {
    id: saveFailedProc
    command: ["/usr/bin/systemctl", "is-failed", "--quiet", root.saveService]
    onExited: function(exitCode, exitStatus) {
      if (exitStatus === 0) {
        root.saveFailedKnown = true
        root.saveFailed = exitCode === 0 || exitCode === 4
      } else {
        root.saveFailedKnown = false
      }
      if (root.saveFailedRefreshPending) {
        root.saveFailedRefreshPending = false
        Qt.callLater(root.refreshSaveFailed)
      }
    }
  }

  Process {
    id: installerProc
    command: ["/usr/bin/test", "-x", root.installerPath]
    onExited: function(exitCode, exitStatus) {
      root.installerAvailableKnown = exitStatus === 0
      root.installerAvailable = exitStatus === 0 && exitCode === 0
      if (root.installerRefreshPending) {
        root.installerRefreshPending = false
        Qt.callLater(root.refreshInstaller)
      }
    }
  }

  Process {
    id: uninstallerProc
    command: ["/usr/bin/test", "-x", root.uninstallerPath]
    onExited: function(exitCode, exitStatus) {
      root.uninstallerAvailableKnown = exitStatus === 0
      root.uninstallerAvailable = exitStatus === 0 && exitCode === 0
      if (root.uninstallerRefreshPending) {
        root.uninstallerRefreshPending = false
        Qt.callLater(root.refreshUninstaller)
      }
    }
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

      Item {
        id: header
        width: column.width
        height: Math.max(headerTitle.implicitHeight, shortcutBox.height)

        Text {
          id: headerTitle
          textFormat: Text.PlainText
          anchors.left: parent.left
          anchors.right: shortcutBox.left
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          text: strings.t("popup.title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          font.bold: true
          wrapMode: Text.NoWrap
          elide: Text.ElideRight
        }

        BorderSurface {
          id: shortcutBox
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: shortcutText.implicitWidth + Style.space(16)
          height: shortcutText.implicitHeight + Style.space(8)
          radius: Style.cornerRadius
          color: Util.alpha(Commons.Color.popups.text, 0.06)
          borderSpec: Border.controlSpec("normal", Commons.Color.popups.text, Commons.Color.accent)

          Text {
            id: shortcutText
            anchors.centerIn: parent
            textFormat: Text.PlainText
            text: strings.t("popup.shortcut")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.caption
            font.bold: true
          }
        }
      }

      Repeater {
        model: [2, 0, 1] // Silent, Normal, Overboost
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

      Rectangle {
        width: column.width
        height: Style.spacing.hairline
        color: Util.alpha(Commons.Color.popups.text, 0.15)
      }

      Item {
        id: persistenceStatusRow
        readonly property real statusGap: Style.space(10)
        readonly property bool stacked: persistenceTitleMetrics.advanceWidth
          + persistenceStatusMetrics.advanceWidth + statusGap > width
        width: column.width
        height: stacked
          ? persistenceTitle.implicitHeight + Style.space(2) + persistenceStatusLabel.implicitHeight
          : Math.max(persistenceTitle.implicitHeight, persistenceStatusLabel.implicitHeight)

        TextMetrics {
          id: persistenceTitleMetrics
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          text: strings.t("popup.persistence.title")
        }

        TextMetrics {
          id: persistenceStatusMetrics
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          text: root.persistenceStatusText
        }

        Text {
          id: persistenceTitle
          textFormat: Text.PlainText
          x: 0
          y: persistenceStatusRow.stacked
            ? 0
            : Math.round((persistenceStatusRow.height - implicitHeight) / 2)
          text: strings.t("popup.persistence.title")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }

        Text {
          id: persistenceStatusLabel
          textFormat: Text.PlainText
          x: persistenceStatusRow.stacked
            ? 0
            : persistenceStatusRow.width - implicitWidth
          y: persistenceStatusRow.stacked
            ? persistenceTitle.y + persistenceTitle.implicitHeight + Style.space(2)
            : Math.round((persistenceStatusRow.height - implicitHeight) / 2)
          text: root.persistenceStatusText
          color: root.persistenceStatusColor
          font.family: Style.font.family
          font.pixelSize: Style.font.body
        }
      }

      Text {
        visible: root.persistenceDetailText !== ""
        width: column.width
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: root.persistenceDetailText
        color: Util.alpha(Commons.Color.popups.text, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }

      Button {
        visible: root.persistenceStatus === "unknown"
          || (root.installerAvailableKnown && root.installerAvailable
              && root.persistenceStatus !== "on")
        width: column.width
        bordered: true
        leftAlign: true
        text: root.persistenceStatus === "unknown"
          ? strings.t("popup.persistence.checkAgain")
          : root.persistenceStatus === "attention"
            ? strings.t("popup.persistence.repair")
            : strings.t("popup.persistence.enable")
        foreground: Commons.Color.popups.text
        onClicked: {
          if (root.persistenceStatus === "unknown") root.recheckPersistence()
          else root.launchInstaller()
        }
      }

      Item {
        id: uninstallRow
        visible: root.persistenceEnabledKnown && root.persistenceInstalled
          && root.uninstallerAvailableKnown && root.uninstallerAvailable
        width: column.width
        height: visible ? uninstallButton.implicitHeight : 0

        Button {
          id: uninstallButton
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          bordered: false
          horizontalPadding: 0
          verticalPadding: Style.space(3)
          text: strings.t("popup.persistence.uninstall")
          foreground: Util.alpha(Commons.Color.popups.text, 0.7)
          fontSize: Style.font.caption
          onClicked: root.launchUninstaller()
        }
      }

      Text {
        visible: (root.persistenceStatus === "off" || root.persistenceStatus === "attention")
          && root.installerAvailableKnown && !root.installerAvailable
        width: column.width
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: strings.t("popup.persistence.commandHint").arg("./scripts/install-persist.sh")
        color: Util.alpha(Commons.Color.popups.text, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }

      Text {
        visible: root.persistenceEnabledKnown && root.persistenceInstalled
          && root.uninstallerAvailableKnown && !root.uninstallerAvailable
        width: column.width
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
        text: strings.t("popup.persistence.commandHint").arg("./scripts/uninstall-persist.sh")
        color: Util.alpha(Commons.Color.popups.text, 0.7)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
