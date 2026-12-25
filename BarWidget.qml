import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// New Year's Eve Ball Drop: bar widget + control panel + large centered desktop
// overlay replicating the One Times Square 60-second ball drop, speaking the
// final 10 seconds in a natural voice, shouting "Happy New Year!" at midnight,
// and playing a public-domain concert band recording of Auld Lang Syne.
Panel {
  id: root
  moduleName: "io.github.thismortalshade-crypto.new-year"
  ipcTarget: "io.github.thismortalshade-crypto.new-year"
  manageIpc: false

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // ---- Appearance & theme harmony
  readonly property bool vertical: bar ? bar.vertical : false
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color popupText: Commons.Color.popups.text
  readonly property color popupDim: Qt.darker(popupText, 1.45)
  readonly property color gold: "#ffd166"
  readonly property color goldBright: "#fff3b0"
  readonly property color midnightBg: "#070d1f"
  readonly property color midnightBorder: Qt.rgba(1.0, 0.82, 0.40, 0.52)
  readonly property color celebratoryRose: "#ff4d6d"
  readonly property color celebratoryCyan: "#38bdf8"

  // Icon glyph: Nerd Font md-firework (U+F0E30)
  readonly property string barGlyph: "\u{F0E30}"

  // Resolve bundled audio folder on disk
  readonly property string audioBaseDir: decodeURIComponent(
    Qt.resolvedUrl("assets/audio").toString().replace(/^file:\/\//, "")
  )

  // Only the primary bar instance auto-triggers the midnight overlay on multi-monitor setups.
  readonly property bool isPrimaryInstance: !bar || !bar.screen || Quickshell.screens.length <= 1 || bar.screen === Quickshell.screens[0]

  // ---- Configurable state (reads inline shell.json overrides if provided)
  property string voiceChoice: {
    var saved = String(setting("voice", "lessac"))
    return (saved === "lessac" || saved === "ryan" || saved === "system") ? saved : "lessac"
  }
  property bool autoTrigger: setting("autoTrigger", true) !== false
  property int volume: {
    var saved = Number(setting("volume", 85))
    return isFinite(saved) && saved >= 0 && saved <= 100 ? Math.round(saved) : 85
  }
  property bool muted: false

  // ---- Clock & countdown state
  property int upcomingYear: Model.targetYear(new Date())
  property int daysLeft: Model.daysUntilNewYear(new Date())
  property var timeBreakdown: Model.formatBreakdown(Model.msUntilNewYear(new Date()))
  property bool newYearsDay: Model.isNewYearsDay(new Date())
  property bool newYearsEve: Model.isNewYearsEve(new Date())

  // ---- Overlay & drop state
  property bool overlayOpen: false
  // "idle" | "live" | "preview"
  property string dropMode: "idle"
  property real remainingMs: Model.TOTAL_DROP_MS
  property real previewDeadlineMs: 0
  property bool celebrating: false
  property bool musicPlaying: false
  property bool pendingAuldLangSyne: false
  property int lastSpokenSecond: 11
  property int pulseTick: 0
  property int autoTriggeredYear: 0
  property int dismissedYear: 0

  readonly property int currentDisplaySecond: Model.displaySecond(remainingMs)
  readonly property bool inFinalTen: !celebrating && currentDisplaySecond > 0 && currentDisplaySecond <= 10
  readonly property real ballProgressValue: celebrating ? 1.0 : Model.ballProgress(remainingMs, Model.TOTAL_DROP_MS)

  readonly property string barLabelText: {
    if (vertical) return ""
    if (overlayOpen && !celebrating) return Model.formatDropClock(remainingMs)
    if (celebrating || newYearsDay) return String(upcomingYear)
    return Commons.I18n.formatNumber(daysLeft)
  }

  readonly property string barTooltip: {
    if (root.opened) return ""
    if (celebrating) return strings.t("tooltipCelebrating").arg(String(upcomingYear))
    if (overlayOpen) return strings.t("tooltipLive").arg(Model.formatDropClock(remainingMs))
    var sub = newYearsDay
      ? strings.t("newYearsDay").arg(String(upcomingYear))
      : (daysLeft === 1
          ? strings.t("newYearsEve")
          : strings.tn("daysShort", daysLeft).arg(Commons.I18n.formatNumber(daysLeft)))
    return Model.neutralizeMarkup(strings.t("tooltipIdle").arg(String(upcomingYear)).arg(sub), 96)
  }

  // ---- Audio playback helpers
  function voiceClipPath(key) {
    return root.audioBaseDir + "/" + Model.voiceFolderFor(root.voiceChoice) + "/" + key + ".ogg"
  }

  function auldLangSynePath() {
    return root.audioBaseDir + "/auld_lang_syne.ogg"
  }

  function speakCountdown(sec) {
    if (root.muted || root.volume <= 0) return
    if (voiceProc.running) voiceProc.running = false
    if (root.voiceChoice === "system") {
      var phrase = Model.spokenTextFor(sec)
      if (phrase === "") return
      voiceProc.command = ["espeak-ng", "-s", sec <= 0 ? "148" : "165", "-p", sec <= 0 ? "62" : "52", "-a", String(Math.round(root.volume * 2)), phrase]
    } else {
      var key = sec <= 0 ? "midnight" : String(sec)
      voiceProc.command = [
        "mpv", "--no-config", "--no-video", "--no-terminal", "--really-quiet",
        "--audio-display=no", "--ytdl=no", "--load-scripts=no",
        "--autoload-files=no", "--access-references=no", "--load-unsafe-playlists=no",
        "--volume=" + String(root.volume),
        root.voiceClipPath(key)
      ]
    }
    voiceProc.running = true
  }

  function startAuldLangSyne() {
    if (root.muted || root.volume <= 0) return
    if (musicProc.running) musicProc.running = false
    musicProc.command = [
      "mpv", "--no-config", "--no-video", "--no-terminal", "--really-quiet",
      "--audio-display=no", "--ytdl=no", "--load-scripts=no",
      "--autoload-files=no", "--access-references=no", "--load-unsafe-playlists=no",
      "--volume=" + String(root.volume),
      root.auldLangSynePath()
    ]
    musicPlaying = true
    musicProc.running = true
  }

  function stopAudio() {
    auldLangSyneDelay.stop()
    pendingAuldLangSyne = false
    musicPlaying = false
    if (voiceProc.running) voiceProc.running = false
    if (musicProc.running) musicProc.running = false
  }

  // ---- Drop lifecycle
  function beginDrop(mode, startSeconds) {
    root.close() // Close the bar's control panel so the desktop overlay takes center stage
    stopAudio()

    var now = new Date()
    upcomingYear = Model.targetYear(now)
    dropMode = mode
    celebrating = false
    pulseTick = 0

    if (mode === "live") {
      remainingMs = Math.min(Model.TOTAL_DROP_MS, Model.msUntilNewYear(now))
      lastSpokenSecond = Math.min(11, Model.displaySecond(remainingMs) + 1)
    } else {
      var clampedSec = Math.max(3, Math.min(60, startSeconds))
      remainingMs = clampedSec * 1000
      previewDeadlineMs = Date.now() + remainingMs
      lastSpokenSecond = Math.min(11, clampedSec + 1)
    }

    overlayOpen = true
    dropTimer.start()
  }

  function startPreview(seconds) {
    beginDrop("preview", seconds)
  }

  function triggerMidnight() {
    if (celebrating) return
    remainingMs = 0
    celebrating = true
    pulseTick += 1
    dropTimer.stop()

    if (!root.muted && root.volume > 0) {
      pendingAuldLangSyne = true
      speakCountdown(0)
    } else {
      pendingAuldLangSyne = false
    }
  }

  function dismissOverlay() {
    if (dropMode === "live") dismissedYear = upcomingYear
    dropTimer.stop()
    stopAudio()
    overlayOpen = false
    celebrating = false
    dropMode = "idle"
    remainingMs = Model.TOTAL_DROP_MS
  }

  function stepDrop() {
    if (!overlayOpen || celebrating) return

    var ms = 0
    if (dropMode === "live") {
      var now = new Date()
      // If local clock rolled past midnight onto Jan 1, hit 0 immediately!
      if (Model.isNewYearsDay(now) && now.getHours() === 0 && now.getMinutes() < 5) {
        ms = 0
      } else {
        ms = Model.msUntilNewYear(now)
      }
    } else {
      ms = Math.max(0, previewDeadlineMs - Date.now())
    }

    remainingMs = ms

    if (ms <= 0) {
      triggerMidnight()
      return
    }

    var sec = Model.displaySecond(ms)
    if (sec <= 10 && sec >= 1 && sec < lastSpokenSecond) {
      lastSpokenSecond = sec
      pulseTick += 1
      speakCountdown(sec)
    }
  }

  function refreshClock() {
    var now = new Date()
    upcomingYear = Model.targetYear(now)
    daysLeft = Model.daysUntilNewYear(now)
    newYearsDay = Model.isNewYearsDay(now)
    newYearsEve = Model.isNewYearsEve(now)
    var ms = Model.msUntilNewYear(now)
    timeBreakdown = Model.formatBreakdown(ms)

    // Switch to 1-second arming when within 5 minutes of midnight on Dec 31.
    var nearMidnight = newYearsEve && ms > 0 && ms <= 300000
    armingTimer.running = nearMidnight && root.autoTrigger && !root.overlayOpen

    // Automatic trigger at 23:59:00 on December 31 (primary bar instance only)
    if (root.isPrimaryInstance && root.autoTrigger && !root.overlayOpen && Model.isInFinalMinute(now)) {
      if (autoTriggeredYear !== upcomingYear && dismissedYear !== upcomingYear) {
        autoTriggeredYear = upcomingYear
        beginDrop("live", 60)
      }
    }
  }

  Component.onCompleted: refreshClock()
  Component.onDestruction: {
    dropTimer.stop()
    stopAudio()
  }

  // ---- Audio processes
  Process {
    id: voiceProc
    onExited: function() {
      if (root.celebrating && root.pendingAuldLangSyne && root.overlayOpen) {
        root.pendingAuldLangSyne = false
        auldLangSyneDelay.restart()
      }
    }
  }

  Process {
    id: musicProc
    onExited: function() {
      root.musicPlaying = false
    }
  }

  Timer {
    id: auldLangSyneDelay
    interval: 220
    repeat: false
    onTriggered: {
      if (root.celebrating && root.overlayOpen && !root.muted) {
        root.startAuldLangSyne()
      }
    }
  }

  // ---- Timers (lightweight while idle!)
  // Once-per-minute heartbeat keeps day count accurate across suspend/resume.
  Timer {
    id: idleClockTimer
    interval: 60000
    repeat: true
    running: true
    onTriggered: root.refreshClock()
  }

  // Runs only during the 5 minutes before midnight on Dec 31 (or while control panel is open).
  Timer {
    id: armingTimer
    interval: 1000
    repeat: true
    running: false
    onTriggered: root.refreshClock()
  }

  Timer {
    id: panelClockTimer
    interval: 1000
    repeat: true
    running: root.opened && !root.overlayOpen
    onTriggered: root.refreshClock()
  }

  // 30fps drift-free drop sync — runs ONLY while the 60s descent is actively underway.
  Timer {
    id: dropTimer
    interval: 33
    repeat: true
    running: false
    onTriggered: root.stepDrop()
  }

  // ---- Shell IPC (omarchy-shell io.github.thismortalshade-crypto.new-year ...)
  ShellIpc {
    target: root.ipcTarget
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
    function preview60(): string { root.startPreview(60); return "ok" }
    function preview12(): string { root.startPreview(12); return "ok" }
    function stop(): string { root.dismissOverlay(); return "ok" }
    function state(): string {
      return root.overlayOpen
        ? (root.celebrating ? "celebrating" : ("dropping:" + root.currentDisplaySecond))
        : "idle"
    }
  }

  // ---- Bar Widget Button
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.barGlyph
    labelText: root.barLabelText
    tooltipText: root.barTooltip
    active: root.overlayOpen || root.celebrating
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        if (root.overlayOpen || root.musicPlaying) root.dismissOverlay()
        else root.startPreview(12)
      } else if (mouseButton === Qt.LeftButton) {
        if (root.overlayOpen) root.dismissOverlay()
        else root.toggle()
      }
    }
  }

  // ---- Control & Settings Panel (opens when clicking bar widget)
  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(316))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      anchors.fill: parent
      implicitHeight: panelColumn.implicitHeight
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: panelColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        // Header row
        Item {
          width: parent.width
          height: Math.max(panelTitle.implicitHeight, yearPill.implicitHeight)

          PlainText {
            id: panelTitle
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: strings.t("title")
            font.pixelSize: Style.font.subtitle
            font.bold: true
          }

          Rectangle {
            id: yearPill
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: yearPillText.implicitWidth + Style.space(14)
            implicitHeight: yearPillText.implicitHeight + Style.space(6)
            radius: implicitHeight / 2
            color: Qt.rgba(1.0, 0.82, 0.40, 0.16)
            border.width: 1
            border.color: Qt.rgba(1.0, 0.82, 0.40, 0.45)

            PlainText {
              id: yearPillText
              anchors.centerIn: parent
              text: String(root.upcomingYear)
              color: root.gold
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }
        }

        // Countdown card
        Rectangle {
          width: parent.width
          implicitHeight: countdownCol.implicitHeight + Style.space(18)
          radius: Style.cornerRadius
          color: Qt.rgba(0.05, 0.09, 0.22, 0.72)
          border.width: 1
          border.color: Qt.rgba(1.0, 0.82, 0.40, 0.30)

          Column {
            id: countdownCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.margins: Style.space(10)
            spacing: Style.space(4)

            PlainText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: strings.t("countdownToYear").arg(String(root.upcomingYear))
              color: root.gold
              font.pixelSize: Style.font.caption
              font.bold: true
            }

            PlainText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: root.newYearsDay
                ? strings.t("happyNewYear")
                : (root.timeBreakdown.days > 0
                    ? Commons.I18n.formatNumber(root.timeBreakdown.days) + "d  " + root.timeBreakdown.hms
                    : root.timeBreakdown.hms)
              color: "#ffffff"
              font.pixelSize: Style.font.title
              font.bold: true
            }

            PlainText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: root.autoTrigger ? strings.t("armedStatus") : strings.t("manualOnlyStatus")
              color: root.popupDim
              font.pixelSize: Style.font.caption
            }
          }
        }

        // Preview / Launch buttons
        Row {
          width: parent.width
          spacing: Style.space(8)

          OverlayActionBtn {
            width: (parent.width - Style.space(8)) * 0.54
            label: strings.t("preview60")
            primary: true
            onClicked: root.startPreview(60)
          }

          OverlayActionBtn {
            width: (parent.width - Style.space(8)) * 0.46
            label: strings.t("preview12")
            primary: false
            onClicked: root.startPreview(12)
          }
        }

        // Voice selector
        Column {
          width: parent.width
          spacing: Style.space(6)

          PlainText {
            text: strings.t("voiceLabel")
            color: root.popupDim
            font.pixelSize: Style.font.caption
            font.bold: true
          }

          Row {
            width: parent.width
            spacing: Style.space(6)

            VoiceChip {
              width: (parent.width - Style.space(12)) / 3
              label: strings.t("voiceLessac")
              selected: root.voiceChoice === "lessac"
              onClicked: root.voiceChoice = "lessac"
            }

            VoiceChip {
              width: (parent.width - Style.space(12)) / 3
              label: strings.t("voiceRyan")
              selected: root.voiceChoice === "ryan"
              onClicked: root.voiceChoice = "ryan"
            }

            VoiceChip {
              width: (parent.width - Style.space(12)) / 3
              label: strings.t("voiceSystem")
              selected: root.voiceChoice === "system"
              onClicked: root.voiceChoice = "system"
            }
          }
        }

        // Volume row
        Row {
          width: parent.width
          spacing: Style.space(8)

          PanelActionButton {
            anchors.verticalCenter: parent.verticalCenter
            iconText: root.muted || root.volume === 0 ? "󰖁" : (root.volume < 45 ? "󰖀" : "󰕾")
            fontSize: Style.font.body
            tooltipText: root.muted ? strings.t("unmute") : strings.t("mute")
            foreground: root.muted ? root.celebratoryRose : root.gold
            hoverColor: root.popupText
            fontFamily: root.fontFamily
            onClicked: root.muted = !root.muted
          }

          PanelSlider {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - Style.space(76)
            bar: root.bar
            minimum: 0
            maximum: 100
            step: 5
            integer: true
            value: root.muted ? 0 : root.volume
            fillColor: root.muted ? root.popupDim : root.gold
            knobColor: root.goldBright
            trackColor: Qt.rgba(root.popupText.r, root.popupText.g, root.popupText.b, 0.16)
            onMoved: function(v) {
              root.volume = Math.round(v)
              if (root.volume > 0 && root.muted) root.muted = false
            }
            onReleased: function(v) {
              root.volume = Math.round(v)
            }
          }

          PlainText {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(34)
            horizontalAlignment: Text.AlignRight
            text: Commons.I18n.formatNumber(root.muted ? 0 : root.volume) + "%"
            color: root.popupDim
            font.pixelSize: Style.font.caption
          }
        }

        // Auto-open toggle row
        Item {
          width: parent.width
          height: Math.max(autoLabel.implicitHeight, autoToggle.implicitHeight)

          PlainText {
            id: autoLabel
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: strings.t("autoTriggerLabel")
            font.pixelSize: Style.font.bodySmall
          }

          ToggleSwitch {
            id: autoToggle
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: root.autoTrigger
            onToggled: function(next) {
              root.autoTrigger = next
              root.refreshClock()
            }
          }
        }
      }
    }
  }

  // ---- LARGE CENTERED DESKTOP OVERLAY (Times Square 60-Second Ball Drop)
  OverlayWindow {
    id: overlay
    shown: root.overlayOpen
    WlrLayershell.namespace: "omarchy-new-year"

    // Translucent midnight scrim behind the showcase card
    Rectangle {
      anchors.fill: parent
      color: Qt.rgba(0.01, 0.02, 0.06, 0.72)
      opacity: root.overlayOpen ? 1 : 0
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic }
      }
    }

    // Click outside the showcase card to dismiss
    MouseArea {
      anchors.fill: parent
      onClicked: root.dismissOverlay()
    }

    // Main centered showcase card — scales gracefully to any display resolution
    BorderSurface {
      id: showcaseCard
      readonly property real maxW: overlay.width > 100 ? overlay.width * 0.84 : 760
      readonly property real maxH: overlay.height > 100 ? overlay.height * 0.86 : 680
      width: Math.round(Math.min(Style.space(760), maxW))
      height: Math.round(Math.min(Style.space(620), maxH))
      anchors.centerIn: parent
      radius: Math.max(Style.cornerRadius, 14)
      color: root.midnightBg
      borderSpec: Border.surfaceSpec("popups", "border", root.celebrating ? root.gold : root.midnightBorder, Math.max(1, Style.space(2)))

      scale: root.overlayOpen ? 1.0 : 0.96
      opacity: root.overlayOpen ? 1.0 : 0.0
      Behavior on scale {
        NumberAnimation {
          duration: Style.duration(200)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
      }

      // Absorb clicks inside the card
      MouseArea { anchors.fill: parent; onClicked: {} }

      // Keyboard shortcuts while overlay is active
      Item {
        id: overlayKeys
        anchors.fill: parent
        focus: root.overlayOpen
        Keys.onEscapePressed: root.dismissOverlay()
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_M) {
            root.muted = !root.muted
            if (root.muted) root.stopAudio()
            event.accepted = true
          } else if (event.key === Qt.Key_R) {
            root.startPreview(root.dropMode === "preview" ? 12 : 60)
            event.accepted = true
          }
        }
      }

      Row {
        id: overlayBody
        anchors.fill: parent
        anchors.margins: Style.space(18)
        spacing: Style.space(20)

        // LEFT: Full-height animated One Times Square Ball Drop Tower
        Rectangle {
          id: towerFrame
          width: Math.round(parent.width * 0.50)
          height: parent.height
          radius: Style.cornerRadius
          color: "#040814"
          border.width: 1
          border.color: root.celebrating ? Qt.rgba(1.0, 0.82, 0.40, 0.65) : Qt.rgba(1.0, 1.0, 1.0, 0.12)
          clip: true

          TimesSquareBall {
            anchors.fill: parent
            active: root.overlayOpen
            progress: root.ballProgressValue
            yearNumber: root.upcomingYear
            finalTen: root.inFinalTen
            celebrating: root.celebrating
            pulseTick: root.pulseTick
            fontFamily: root.fontFamily
          }

          // Top subtle badge inside tower scene
          Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.margins: Style.space(10)
            implicitWidth: modeBadgeText.implicitWidth + Style.space(14)
            implicitHeight: modeBadgeText.implicitHeight + Style.space(6)
            radius: implicitHeight / 2
            color: root.dropMode === "live" ? Qt.rgba(0.96, 0.25, 0.37, 0.85) : Qt.rgba(0.10, 0.16, 0.30, 0.82)
            border.width: 1
            border.color: root.dropMode === "live" ? "#fda4af" : Qt.rgba(1.0, 0.82, 0.40, 0.45)

            PlainText {
              id: modeBadgeText
              anchors.centerIn: parent
              text: root.dropMode === "live" ? strings.t("liveBadge") : strings.t("previewBadge")
              color: "#ffffff"
              font.pixelSize: Style.font.caption
              font.bold: true
            }
          }
        }

        // RIGHT: Dramatic Countdown Marquee, Celebration Banner & Controls
        Item {
          width: parent.width - towerFrame.width - Style.space(20)
          height: parent.height

          Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.topMargin: Style.space(10)
            spacing: Style.space(14)

            // Header subtitle
            PlainText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: strings.t("timesSquareHeader")
              color: root.gold
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.8
            }

            // Phase banner pill
            Rectangle {
              anchors.horizontalCenter: parent.horizontalCenter
              implicitWidth: phaseLabel.implicitWidth + Style.space(22)
              implicitHeight: phaseLabel.implicitHeight + Style.space(8)
              radius: implicitHeight / 2
              color: root.celebrating
                ? Qt.rgba(1.0, 0.82, 0.40, 0.22)
                : (root.inFinalTen ? Qt.rgba(1.0, 0.30, 0.43, 0.22) : Qt.rgba(0.22, 0.74, 0.97, 0.16))
              border.width: 1
              border.color: root.celebrating
                ? root.gold
                : (root.inFinalTen ? root.celebratoryRose : Qt.rgba(0.22, 0.74, 0.97, 0.45))

              PlainText {
                id: phaseLabel
                anchors.centerIn: parent
                text: root.celebrating
                  ? strings.t("happyNewYearYear").arg(String(root.upcomingYear))
                  : (root.inFinalTen ? strings.t("finalTenBanner") : strings.t("finalMinuteBanner"))
                color: root.celebrating ? root.goldBright : (root.inFinalTen ? "#fda4af" : "#bae6fd")
                font.pixelSize: Style.font.caption
                font.bold: true
                font.letterSpacing: 1.2
              }
            }

            // Giant Hero Countdown Readout / Happy New Year Cheer
            Item {
              width: parent.width
              height: Style.space(196)

              // Countdown digits (60..1)
              PlainText {
                id: heroDigits
                anchors.centerIn: parent
                visible: !root.celebrating
                text: root.inFinalTen
                  ? String(root.currentDisplaySecond)
                  : Model.formatDropClock(root.remainingMs)
                color: root.inFinalTen ? root.goldBright : "#ffffff"
                font.pixelSize: root.inFinalTen ? Style.space(128) : Style.space(76)
                font.bold: true

                scale: 1.0
                Behavior on scale {
                  NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
                }

                Connections {
                  target: root
                  function onPulseTickChanged() {
                    if (!root.celebrating && root.inFinalTen && Style.duration(1000) > 0) {
                      heroPulseAnim.restart()
                    }
                  }
                }

                SequentialAnimation {
                  id: heroPulseAnim
                  NumberAnimation { target: heroDigits; property: "scale"; from: 1.18; to: 1.0; duration: Style.duration(260); easing.type: Easing.OutCubic }
                }
              }

              // Midnight "HAPPY NEW YEAR!" + Year Celebration
              Column {
                anchors.centerIn: parent
                width: parent.width
                spacing: Style.space(8)
                visible: root.celebrating

                PlainText {
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.WordWrap
                  text: strings.t("happyNewYear")
                  color: root.goldBright
                  font.pixelSize: Style.space(34)
                  font.bold: true
                }

                PlainText {
                  width: parent.width
                  horizontalAlignment: Text.AlignHCenter
                  text: String(root.upcomingYear)
                  color: root.gold
                  font.pixelSize: Style.space(66)
                  font.bold: true
                }
              }
            }

            // Smooth 60-second ball descent progress bar
            Column {
              width: parent.width
              spacing: Style.space(6)

              Rectangle {
                width: parent.width
                height: Style.space(8)
                radius: height / 2
                color: Qt.rgba(1.0, 1.0, 1.0, 0.12)
                clip: true

                Rectangle {
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  width: parent.width * root.ballProgressValue
                  radius: height / 2
                  gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "#38bdf8" }
                    GradientStop { position: 0.65; color: "#ffd166" }
                    GradientStop { position: 1.0; color: "#fff3b0" }
                  }
                }
              }

              // Music / Now Playing banner when Auld Lang Syne starts
              Rectangle {
                width: parent.width
                visible: root.celebrating
                implicitHeight: nowPlayingText.implicitHeight + Style.space(14)
                radius: Style.cornerRadius
                color: Qt.rgba(1.0, 0.82, 0.40, 0.12)
                border.width: 1
                border.color: Qt.rgba(1.0, 0.82, 0.40, 0.32)

                PlainText {
                  id: nowPlayingText
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.margins: Style.space(10)
                  horizontalAlignment: Text.AlignHCenter
                  wrapMode: Text.WordWrap
                  text: root.musicPlaying
                    ? ("♪  " + strings.t("nowPlaying"))
                    : (root.muted ? strings.t("mute") : strings.t("happyNewYearYear").arg(String(root.upcomingYear)))
                  color: root.goldBright
                  font.pixelSize: Style.font.caption
                }
              }
            }
          }

          // Bottom controls pinned to footer of right pane
          Column {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: Style.space(10)

            Row {
              width: parent.width
              spacing: Style.space(8)

              OverlayActionBtn {
                width: (parent.width - Style.space(16)) / 3
                label: root.muted ? strings.t("unmute") : strings.t("mute")
                primary: false
                onClicked: {
                  root.muted = !root.muted
                  if (root.muted) root.stopAudio()
                }
              }

              OverlayActionBtn {
                width: (parent.width - Style.space(16)) / 3
                label: strings.t("replay")
                primary: false
                onClicked: root.startPreview(12)
              }

              OverlayActionBtn {
                width: (parent.width - Style.space(16)) / 3
                label: root.musicPlaying ? strings.t("stopMusic") : strings.t("close")
                primary: true
                onClicked: {
                  if (root.musicPlaying) root.stopAudio()
                  else root.dismissOverlay()
                }
              }
            }

            PlainText {
              width: parent.width
              horizontalAlignment: Text.AlignHCenter
              text: strings.t("escHint")
              color: Qt.rgba(0.75, 0.82, 0.94, 0.58)
              font.pixelSize: Style.font.caption
            }
          }
        }
      }
    }
  }

  // ---- Local helper components
  component PlainText: Text {
    textFormat: Text.PlainText
    color: Commons.Color.popups.text
    font.family: root.fontFamily
  }

  component OverlayActionBtn: Rectangle {
    id: btn
    property string label: ""
    property bool primary: false
    signal clicked()

    implicitHeight: Style.space(34)
    radius: Style.cornerRadius
    color: primary
      ? (btnArea.containsMouse ? "#ffe08a" : root.gold)
      : (btnArea.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.16) : Qt.rgba(1.0, 1.0, 1.0, 0.09))
    border.width: 1
    border.color: primary ? root.goldBright : Qt.rgba(1.0, 1.0, 1.0, 0.20)
    scale: btnArea.pressed ? 0.97 : 1.0
    Behavior on scale {
      NumberAnimation { duration: Style.duration(110); easing.type: Easing.OutCubic }
    }

    PlainText {
      anchors.centerIn: parent
      width: parent.width - Style.space(10)
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: btn.label
      color: btn.primary ? "#090f1f" : "#f8fafc"
      font.pixelSize: Style.font.caption
      font.bold: true
    }

    MouseArea {
      id: btnArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: btn.clicked()
    }
  }

  component VoiceChip: Rectangle {
    id: chip
    property string label: ""
    property bool selected: false
    signal clicked()

    implicitHeight: Style.space(28)
    radius: Style.cornerRadius
    color: selected
      ? Qt.rgba(1.0, 0.82, 0.40, 0.24)
      : (chipArea.containsMouse ? Qt.rgba(1.0, 1.0, 1.0, 0.11) : Qt.rgba(1.0, 1.0, 1.0, 0.05))
    border.width: 1
    border.color: selected ? root.gold : Qt.rgba(1.0, 1.0, 1.0, 0.16)

    PlainText {
      anchors.centerIn: parent
      width: parent.width - Style.space(8)
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      text: chip.label
      color: chip.selected ? root.goldBright : root.popupText
      font.pixelSize: Style.font.caption
      font.bold: chip.selected
    }

    MouseArea {
      id: chipArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: chip.clicked()
    }
  }
}
