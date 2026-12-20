import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Fan mode OSD. It is a panel plugin rather than an omarchy-osd caller because
// omarchy-osd only lays an icon and a message out side by side and pins the
// icon to Style.font.displayLarge. The fan glyph should sit above its label and
// be large enough to read at a glance, so this panel draws its own vertical
// card on the same surface style.
Item {
  id: root

  property bool opened: false
  property string icon: ""
  property string message: ""
  property int duration: 900

  readonly property color cardColor:
    Util.alpha(Commons.Color.popups.background, Math.min(Commons.Color.popups.background.a, 0.35))
  readonly property var cardBorder:
    Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(2)))

  readonly property int pad: Style.space(16)
  readonly property int gap: Style.space(12)
  // Bigger than the stock OSD icon, while still tracking the theme's display
  // token so a host that scales fonts scales this card with everything else.
  readonly property int iconPixelSize: Math.round(Style.font.displayLarge * 3.5)
  readonly property int maxMessageWidth: Style.space(360)

  readonly property int iconInkWidth: Math.ceil(iconMetrics.tightBoundingRect.width)
  readonly property int iconInkHeight: Math.ceil(iconMetrics.tightBoundingRect.height)
  readonly property int iconWidth: Math.ceil(Math.max(iconMetrics.advanceWidth, root.iconInkWidth))
  readonly property int iconHeight: Math.ceil(Math.max(iconMetrics.height, root.iconInkHeight))
  readonly property int messageWidth: Math.min(Math.ceil(messageMetrics.advanceWidth), root.maxMessageWidth)
  readonly property int contentWidth: Math.max(root.iconWidth, root.messageWidth, Style.space(180))
  // Nerd Font glyphs draw outside their advance width, so the card gets a
  // little extra side padding on top of the stock pad to keep the fan blades
  // clear of the card edge.
  readonly property int horizontalPad: root.pad + Style.space(8)

  function open(payloadJson) {
    try {
      var p = JSON.parse(payloadJson || "{}")
      icon = p.icon === undefined ? "" : String(p.icon)
      message = p.message === undefined ? "" : String(p.message)
      var parsedDuration = Number(p.duration)
      duration = isFinite(parsedDuration) && parsedDuration > 0 ? parsedDuration : 900
      opened = true
      hideTimer.restart()
    } catch (e) {
      console.warn("Osd.open: invalid payload", e)
    }
  }

  function close() {
    opened = false
    hideTimer.stop()
  }

  Timer {
    id: hideTimer
    interval: root.duration
    onTriggered: root.opened = false
  }

  TextMetrics {
    id: iconMetrics
    font.family: Style.font.family
    font.pixelSize: root.iconPixelSize
    text: root.icon
  }

  TextMetrics {
    id: messageMetrics
    font.family: Style.font.family
    font.bold: true
    font.pixelSize: Style.font.title
    text: root.message
  }

  OverlayWindow {
    id: panel
    shown: root.opened
    shownKeyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "io-github-andreizhvaleuski-asus-notebook-fan-mode-osd"
    // Visual-only surface: keep the layer-shell input region empty so the OSD
    // never blocks clicks to the desktop below it.
    mask: Region {}

    BorderSurface {
      id: card
      width: card.borderLeft + root.horizontalPad * 2 + root.contentWidth + card.borderRight
      height: card.borderTop + root.pad * 2 + content.implicitHeight + card.borderBottom
      anchors.horizontalCenter: parent.horizontalCenter
      anchors.bottom: parent.bottom
      anchors.bottomMargin: Style.space(67)
      color: root.cardColor
      borderSpec: root.cardBorder
      radius: Style.cornerRadius
      opacity: root.opened ? 1 : 0

      Column {
        id: content
        x: card.borderLeft + root.horizontalPad
        y: card.borderTop + root.pad
        width: root.contentWidth
        spacing: root.gap

        Item {
          width: content.width
          height: root.iconHeight

          Text {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.round((parent.width - root.iconInkWidth) / 2 - iconMetrics.tightBoundingRect.x)
            textFormat: Text.PlainText
            text: root.icon
            font.family: Style.font.family
            font.pixelSize: root.iconPixelSize
            color: Commons.Color.popups.text
          }
        }

        Text {
          width: content.width
          horizontalAlignment: Text.AlignHCenter
          textFormat: Text.PlainText
          text: root.message
          font.family: Style.font.family
          font.bold: true
          font.pixelSize: Style.font.title
          color: Commons.Color.popups.text
          elide: Text.ElideRight
          maximumLineCount: 1
        }
      }
    }
  }
}
