import QtQuick
import QtQuick.Controls as Controls
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Collab: a ship in the bar for `share` / `collabd`. Idle it sits in the bar's
// normal color; while a session runs it turns the urgent color. Left click
// opens the menu: your ID, the session code, who is connected, and every
// action. Right click during a session jumps to your live view of it.
// `share` and `collabd` call `omarchy-shell mm.collab refresh` whenever
// something changes, so the widget never polls.
BarWidget {
  id: root
  moduleName: "mm.collab"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  readonly property string home: Quickshell.env("HOME")
  readonly property string shareCmd: home + "/.local/bin/share"
  readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000") + "/collab"
  readonly property string barFont: root.bar ? root.bar.fontFamily : Style.font.family

  property bool sharing: false
  property bool viewOnly: true
  property string appName: ""
  property string code: ""
  property string folders: ""
  property string peers: ""
  property string myId: ""
  property bool passwordAccess: false
  property int portStatus: -1
  property bool popupOpen: false

  function close() { popupOpen = false }
  function run(cmd) { if (root.bar) root.bar.run(cmd) }
  function share(args) { run(shareCmd + (args ? " " + args : "")) }

  function refresh() {
    if (!portChange.running) portCheck.running = true
    infoFile.reload()
    modeFile.reload()
    peersFile.reload()
    idFile.reload()
    accessFile.reload()
  }

  // Everything below comes from files `share` and `collabd` write, but is
  // bounded anyway and only ever shown as plain text.
  function field(lines, key) {
    for (var i = 0; i < lines.length; i++) {
      var m = lines[i].match(/^([A-Za-z]+):\s*(.*)$/)
      if (m && m[1] === key) return m[2].trim().slice(0, 240)
    }
    return ""
  }

  function groupDigits(s) {
    return String(s || "").replace(/\D/g, "").slice(0, 12).replace(/(\d{3})(?=\d)/g, "$1 ")
  }

  function parse(text) {
    var lines = String(text || "").slice(0, 4096).split("\n")
    appName = field(lines, "Sharing").split(/\s+/)[0] || ""
    code = groupDigits(field(lines, "Code"))
    var f = field(lines, "Folders")
    // "/long/path/projX (rw);/x/docs (ro)" -> "projX (rw), docs (ro)"
    folders = f === "none" ? "" : f.split(/;\s*/).map(function(entry) {
      var m = entry.match(/^(.*?)\s*(\((?:rw|ro)\))?$/)
      var name = (m ? m[1] : entry).replace(/\/+$/, "").split("/").pop()
      return name + (m && m[2] ? " " + m[2] : "")
    }).join(", ")
    sharing = appName !== "" && code !== ""
  }

  function clear() {
    sharing = false
    appName = code = folders = peers = ""
  }

  function act(action) {
    var copy = function(text) { return "sh -c 'printf %s " + text.replace(/\D/g, "") + " | wl-copy'" }
    switch (action) {
      case "pick": share(""); break
      case "chromium": share("start -- chromium"); break
      case "connect": share("connect"); break
      case "access": share("access toggle"); break
      case "password": share("password"); break
      case "copyId": run(copy(myId)); break
      case "watch": share("focus"); break
      case "open": share("open"); break
      case "control": share(viewOnly ? "control" : "watch"); break
      case "copyCode": run(copy(code)); break
      case "stop": share("stop"); break
    }
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  FileView {
    id: infoFile
    path: root.runDir + "/info"
    printErrors: false
    onLoaded: root.parse(text())
    onLoadFailed: root.clear()
  }
  FileView {
    id: modeFile
    path: root.runDir + "/viewonly"
    printErrors: false
    onLoaded: root.viewOnly = text().trim() !== "0"
    onLoadFailed: root.viewOnly = true
  }
  FileView {
    id: peersFile
    path: root.runDir + "/peers"
    printErrors: false
    onLoaded: root.peers = text().slice(0, 1024).split("\n").map(function(s) {
      return s.trim().slice(0, 64)
    }).filter(function(s) { return s !== "" }).slice(0, 8).join(", ")
    onLoadFailed: root.peers = ""
  }
  FileView {
    id: idFile
    path: root.home + "/.local/share/collab/id"
    printErrors: false
    onLoaded: root.myId = root.groupDigits(text())
    onLoadFailed: root.myId = ""
  }
  FileView {
    id: accessFile
    path: root.home + "/.config/collab/access.json"
    printErrors: false
    onLoaded: {
      var a = {}
      try { a = JSON.parse(text().slice(0, 4096)) } catch (e) { a = {} }
      root.passwordAccess = a.enabled === true && typeof a.hash === "string" && a.hash !== ""
    }
    onLoadFailed: root.passwordAccess = false
  }

  ShellIpc {
    target: "mm.collab"
    function refresh(): void { root.refresh() }
    function toggle(): void { root.refresh(); root.popupOpen = !root.popupOpen }
  }

  Process {
    id: portCheck
    command: [root.shareCmd, "port-status"]
    onExited: function(code, status) {
      root.portStatus = status === 0 && (code === 0 || code === 1) ? code : -1
    }
  }

  Process {
    id: portChange
    onExited: portCheck.running = true
  }

  Timer {
    interval: 2500
    running: root.popupOpen && !portChange.running
    repeat: true
    onTriggered: portCheck.running = true
  }

  Component.onCompleted: refresh()

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰈓"
    active: root.sharing
    tooltipText: root.sharing
      ? strings.t("tooltipSharing").arg(root.appName).arg(root.code)
      : strings.t("tooltipIdle").arg(root.myId)
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton && root.sharing) {
        root.act("watch")
      } else {
        root.refresh()
        root.popupOpen = !root.popupOpen
      }
    }
  }

  component Label: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: Style.font.family
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }

  component InfoRow: Row {
    property string label: ""
    property string value: ""
    property bool mono: false
    width: column.width - Style.spacing.controlPaddingX
    spacing: Style.space(8)
    Label {
      width: Style.space(84)
      text: parent.label
      opacity: 0.65
    }
    Label {
      width: parent.width - Style.space(92)
      text: parent.value
      font.family: parent.mono ? root.barFont : Style.font.family
      font.bold: parent.mono
    }
  }

  // Every row runs one thing and closes the menu, except toggles, which stay
  // open so their checkmark shows the new state.
  component MenuRow: PopupMenuRow {
    property string action: ""
    property bool keepOpen: false
    onTriggered: {
      if (!keepOpen) root.close()
      root.act(action)
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(310))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(4)

      Row {
        spacing: Style.space(8)
        leftPadding: Style.spacing.controlPaddingX
        bottomPadding: Style.space(4)
        Label {
          text: "󰈓"
          font.family: root.barFont
          font.pixelSize: Style.font.subtitle
          color: root.sharing ? Commons.Color.urgent : Commons.Color.popups.text
          anchors.verticalCenter: parent.verticalCenter
        }
        Label {
          text: root.sharing ? strings.t("sharing").arg(root.appName) : strings.t("idle")
          font.pixelSize: Style.font.subtitle
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Column {
        width: parent.width
        leftPadding: Style.spacing.controlPaddingX
        bottomPadding: Style.space(4)
        spacing: Style.space(3)
        InfoRow { label: strings.t("yourId"); value: root.myId; mono: true }
        InfoRow { visible: root.sharing; label: strings.t("code"); value: root.code; mono: true }
        InfoRow { visible: root.sharing; label: strings.t("folders"); value: root.folders || strings.t("noFolders") }
        InfoRow { visible: root.sharing; label: strings.t("connected"); value: root.peers || strings.t("nobody") }
      }

      PanelSeparator { foreground: Commons.Color.popups.text }

      // Not sharing.
      MenuRow { visible: !root.sharing; text: strings.t("shareApp"); action: "pick" }
      MenuRow { visible: !root.sharing; text: strings.t("shareOpen"); action: "open" }
      MenuRow { visible: !root.sharing; text: strings.t("quickChromium"); action: "chromium" }
      MenuRow { visible: !root.sharing; text: strings.t("connect"); action: "connect" }

      // Sharing.
      MenuRow { visible: root.sharing; text: strings.t("watch"); action: "watch" }
      MenuRow { visible: root.sharing; text: strings.t("takeControl"); action: "control"; checked: !root.viewOnly; keepOpen: true }
      MenuRow { visible: root.sharing; text: strings.t("copyCode"); action: "copyCode" }

      PanelSeparator { foreground: Commons.Color.popups.text }

      MenuRow { visible: root.sharing; text: strings.t("stop"); action: "stop" }
      MenuRow { visible: !root.sharing; text: strings.t("allowPassword"); action: "access"; checked: root.passwordAccess; keepOpen: true }
      MenuRow { visible: !root.sharing; text: strings.t("setPassword"); action: "password" }
      MenuRow { visible: !root.sharing; text: strings.t("copyId"); action: "copyId" }
      Controls.CheckBox {
        id: hostingSwitch
        width: parent.width
        implicitHeight: Style.spacing.controlHeight
        leftPadding: Style.spacing.controlPaddingX
        rightPadding: Style.spacing.controlPaddingX
        checked: root.portStatus === 0
        nextCheckState: function() { return checkState }
        enabled: !portChange.running && root.portStatus >= 0
        text: strings.t(portChange.running ? "portChanging" : root.portStatus < 0
                        ? "portUnknown" : checked ? "portOpen" : "portClosed")
        background: Rectangle {
          color: hostingSwitch.hovered || hostingSwitch.visualFocus ? Style.hoverFill : "transparent"
          radius: Style.cornerRadius
        }
        contentItem: Label {
          text: hostingSwitch.text
          verticalAlignment: Text.AlignVCenter
          rightPadding: hostingSwitch.indicator.width + Style.space(8)
        }
        indicator: Rectangle {
          anchors.right: parent.right
          anchors.rightMargin: hostingSwitch.rightPadding
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(42)
          height: Style.space(22)
          radius: height / 2
          color: hostingSwitch.checked ? "#23834a" : "#575b67"
          Rectangle {
            height: parent.height - Style.space(6)
            width: height
            radius: height / 2
            anchors.verticalCenter: parent.verticalCenter
            x: hostingSwitch.checked ? parent.width - width - Style.space(3) : Style.space(3)
            color: "white"
          }
        }
        onClicked: {
          portChange.command = [root.shareCmd, checked ? "close-port" : "open-port"]
          portChange.running = true
        }
      }
    }
  }
}
