import QtQuick
import qs.Commons

// Animated replica of the One Times Square New Year's Eve Ball Drop:
// midnight Manhattan skyline, illuminated flagpole, descending Waterford
// crystal geodesic ball, glowing year marquee, and midnight fireworks/confetti.
Item {
  id: scene

  // 0.0 = top of flagpole (60s left), 1.0 = bottom atop the year marquee (0s)
  property real progress: 0.0
  property int yearNumber: 2027
  property bool active: false
  property bool finalTen: false
  property bool celebrating: false
  property int pulseTick: 0
  property string fontFamily: Style.font.family

  // Keep architectural artwork coordinates fixed in RTL locales.
  LayoutMirroring.enabled: false
  LayoutMirroring.childrenInherit: true

  readonly property bool motionAllowed: Style.duration(1000) > 0
  property real animTime: 0.0
  property real pulsePhase: 1.0
  property var fireworks: []
  property var confetti: []
  property real nextFireworkAt: 0.0
  property int lastCelebrationState: 0

  onPulseTickChanged: {
    if (pulseTick > 0) {
      pulsePhase = 0.0
      canvas.requestPaint()
    }
  }

  onProgressChanged: canvas.requestPaint()
  onYearNumberChanged: canvas.requestPaint()
  onFinalTenChanged: canvas.requestPaint()

  onCelebratingChanged: {
    if (celebrating) {
      pulsePhase = 0.0
      initCelebrationParticles()
      nextFireworkAt = animTime
    } else {
      fireworks = []
      confetti = []
    }
    canvas.requestPaint()
  }

  function spawnFireworkBurst(cx, cy) {
    var palettes = [
      ["#ffd166", "#fff3b0", "#ff9f1c"],
      ["#ff4d6d", "#ff8fa3", "#fff0f3"],
      ["#38bdf8", "#a5f3fc", "#ffffff"],
      ["#34d399", "#a7f3d0", "#fef08a"],
      ["#c084fc", "#f0abfc", "#ffffff"]
    ]
    var pal = palettes[Math.floor(Math.random() * palettes.length)]
    var count = 26
    var sparks = []
    for (var i = 0; i < count; i++) {
      var angle = (i / count) * Math.PI * 2 + (Math.random() - 0.5) * 0.14
      var speed = 0.9 + Math.random() * 1.45
      sparks.push({
        vx: Math.cos(angle) * speed,
        vy: Math.sin(angle) * speed,
        color: pal[i % pal.length],
        size: 1.4 + Math.random() * 1.6
      })
    }
    fireworks.push({
      x: cx,
      y: cy,
      age: 0.0,
      life: 1.35 + Math.random() * 0.45,
      sparks: sparks
    })
    if (fireworks.length > 8) fireworks.shift()
  }

  function initCelebrationParticles() {
    fireworks = []
    spawnFireworkBurst(0.24, 0.24)
    spawnFireworkBurst(0.76, 0.20)
    spawnFireworkBurst(0.50, 0.14)

    var colors = ["#ffd166", "#ff4d6d", "#38bdf8", "#34d399", "#c084fc", "#ffffff", "#fb923c"]
    var list = []
    for (var i = 0; i < 64; i++) {
      list.push({
        x: Math.random(),
        y: -Math.random() * 0.65,
        vy: 0.14 + Math.random() * 0.18,
        swayAmp: 0.012 + Math.random() * 0.02,
        swayFreq: 1.8 + Math.random() * 2.4,
        phase: Math.random() * Math.PI * 2,
        w: 4 + Math.random() * 5,
        h: 2.5 + Math.random() * 3.5,
        color: colors[i % colors.length]
      })
    }
    confetti = list
  }

  Timer {
    id: frameTimer
    interval: 33
    repeat: true
    running: scene.active && scene.motionAllowed
    onTriggered: {
      var dt = 0.033
      scene.animTime += dt
      if (scene.pulsePhase < 1.0) {
        scene.pulsePhase = Math.min(1.0, scene.pulsePhase + dt * 1.35)
      }
      if (scene.celebrating) {
        if (scene.animTime >= scene.nextFireworkAt) {
          scene.spawnFireworkBurst(0.16 + Math.random() * 0.68, 0.11 + Math.random() * 0.30)
          scene.nextFireworkAt = scene.animTime + 0.52 + Math.random() * 0.45
        }
        var activeFw = []
        for (var i = 0; i < scene.fireworks.length; i++) {
          var fw = scene.fireworks[i]
          fw.age += dt
          if (fw.age < fw.life) activeFw.push(fw)
        }
        scene.fireworks = activeFw

        for (var j = 0; j < scene.confetti.length; j++) {
          var c = scene.confetti[j]
          c.y += c.vy * dt
          if (c.y > 1.06) {
            c.y = -0.05
            c.x = Math.random()
          }
        }
      }
      canvas.requestPaint()
    }
  }

  Canvas {
    id: canvas
    anchors.fill: parent
    renderStrategy: Canvas.Cooperative

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
      var ctx = getContext("2d")
      var w = width
      var h = height
      if (w <= 2 || h <= 2) return

      ctx.clearRect(0, 0, w, h)
      var t = scene.animTime
      var p = Math.max(0, Math.min(1, scene.progress))
      var cx = w * 0.5

      // 1. Midnight Manhattan sky gradient
      var sky = ctx.createLinearGradient(0, 0, 0, h)
      sky.addColorStop(0.0, "#040814")
      sky.addColorStop(0.42, "#0a1530")
      sky.addColorStop(0.78, "#13244a")
      sky.addColorStop(1.0, "#191c34")
      ctx.fillStyle = sky
      ctx.fillRect(0, 0, w, h)

      // 2. Sweeping Times Square searchlights behind the tower
      var beamCount = 3
      for (var b = 0; b < beamCount; b++) {
        var sweep = Math.sin(t * (0.45 + b * 0.17) + b * 2.1) * 0.42
        var bx = cx + (b - 1) * w * 0.22
        var by = h * 0.88
        var tipX = bx + Math.sin(sweep) * h * 0.92
        var tipY = -h * 0.05
        var beamGrad = ctx.createLinearGradient(bx, by, tipX, tipY)
        var beamAlpha = scene.celebrating ? 0.14 : (scene.finalTen ? 0.10 : 0.065)
        var beamColor = b === 1 ? "255, 214, 102" : (b === 0 ? "96, 165, 250" : "244, 114, 182")
        beamGrad.addColorStop(0.0, "rgba(" + beamColor + "," + beamAlpha + ")")
        beamGrad.addColorStop(1.0, "rgba(" + beamColor + ",0)")
        ctx.fillStyle = beamGrad
        ctx.beginPath()
        ctx.moveTo(bx - 10, by)
        ctx.lineTo(tipX - w * 0.11, tipY)
        ctx.lineTo(tipX + w * 0.11, tipY)
        ctx.lineTo(bx + 10, by)
        ctx.closePath()
        ctx.fill()
      }

      // 3. Distant twinkling stars
      var stars = [
        [0.10, 0.08, 1.3], [0.22, 0.13, 1.0], [0.34, 0.06, 1.5], [0.43, 0.15, 0.9],
        [0.62, 0.07, 1.4], [0.74, 0.12, 1.1], [0.87, 0.09, 1.5], [0.91, 0.21, 1.0],
        [0.14, 0.24, 1.1], [0.29, 0.28, 0.9], [0.71, 0.26, 1.2], [0.82, 0.31, 0.9],
        [0.08, 0.38, 1.0], [0.93, 0.36, 1.2], [0.18, 0.44, 0.9], [0.84, 0.43, 1.0]
      ]
      for (var s = 0; s < stars.length; s++) {
        var st = stars[s]
        var tw = 0.35 + 0.65 * (0.5 + 0.5 * Math.sin(t * 2.2 + s * 1.7))
        ctx.fillStyle = "rgba(235, 244, 255," + (tw * 0.85).toFixed(3) + ")"
        ctx.beginPath()
        ctx.arc(w * st[0], h * st[1], st[2], 0, Math.PI * 2)
        ctx.fill()
      }

      // 4. Midnight fireworks in the sky behind the flagpole
      if (scene.celebrating && scene.fireworks.length > 0) {
        for (var fi = 0; fi < scene.fireworks.length; fi++) {
          var fw = scene.fireworks[fi]
          var prog = fw.age / fw.life
          var fade = Math.max(0, 1.0 - prog)
          var fx = fw.x * w
          var fy = fw.y * h
          var radiusScale = Math.min(w, h) * 0.16 * (1.0 - Math.pow(1.0 - prog, 2.3))

          // Center flash during initial burst
          if (prog < 0.25) {
            var flashR = Math.min(w, h) * 0.09 * (1.0 - prog / 0.25)
            var flashGrad = ctx.createRadialGradient(fx, fy, 0, fx, fy, flashR)
            flashGrad.addColorStop(0, "rgba(255,255,240," + ((1 - prog * 4) * 0.85).toFixed(2) + ")")
            flashGrad.addColorStop(1, "rgba(255,210,120,0)")
            ctx.fillStyle = flashGrad
            ctx.beginPath()
            ctx.arc(fx, fy, flashR, 0, Math.PI * 2)
            ctx.fill()
          }

          for (var si = 0; si < fw.sparks.length; si++) {
            var sp = fw.sparks[si]
            var gravity = prog * prog * Math.min(w, h) * 0.085
            var sx = fx + sp.vx * radiusScale
            var sy = fy + sp.vy * radiusScale + gravity
            var tailScale = Math.max(0, radiusScale * 0.72)
            var tx = fx + sp.vx * tailScale
            var ty = fy + sp.vy * tailScale + gravity * 0.65

            ctx.globalAlpha = fade * 0.65
            ctx.strokeStyle = sp.color
            ctx.lineWidth = Math.max(1.0, sp.size * 0.75)
            ctx.beginPath()
            ctx.moveTo(tx, ty)
            ctx.lineTo(sx, sy)
            ctx.stroke()

            ctx.globalAlpha = fade
            ctx.fillStyle = sp.color
            ctx.beginPath()
            ctx.arc(sx, sy, sp.size * (0.6 + 0.4 * fade), 0, Math.PI * 2)
            ctx.fill()
          }
          ctx.globalAlpha = 1.0
        }
      }

      // 5. Flanking Midtown Manhattan skyscraper silhouettes
      var buildings = [
        [0.00, 0.64, 0.13, 0.36],
        [0.11, 0.56, 0.14, 0.44],
        [0.23, 0.68, 0.13, 0.32],
        [0.64, 0.66, 0.13, 0.34],
        [0.75, 0.54, 0.15, 0.46],
        [0.88, 0.62, 0.12, 0.38]
      ]
      for (var bi = 0; bi < buildings.length; bi++) {
        var bd = buildings[bi]
        var bx0 = bd[0] * w
        var by0 = bd[1] * h
        var bw = bd[2] * w
        var bh = bd[3] * h
        ctx.fillStyle = bi % 2 === 0 ? "#091022" : "#0c162e"
        ctx.fillRect(bx0, by0, bw, bh)
        ctx.strokeStyle = "rgba(148, 163, 184, 0.10)"
        ctx.lineWidth = 1
        ctx.strokeRect(bx0 + 0.5, by0 + 0.5, bw - 1, bh)

        // Subtle warm lit windows
        var cols = Math.max(2, Math.floor(bw / 11))
        var rows = Math.max(4, Math.floor(bh / 14))
        for (var r = 1; r < rows - 1; r++) {
          for (var c = 0; c < cols; c++) {
            var hash = Math.sin((bi + 1) * 12.9898 + r * 78.233 + c * 37.719) * 43758.5453
            var frac = hash - Math.floor(hash)
            if (frac > 0.62) {
              var wx = bx0 + 5 + c * ((bw - 10) / cols)
              var wy = by0 + 8 + r * 12
              ctx.fillStyle = frac > 0.88 ? "rgba(255, 224, 140, 0.42)" : "rgba(186, 220, 255, 0.22)"
              ctx.fillRect(wx, wy, 4, 5)
            }
          }
        }
      }

      // Key vertical geometry for One Times Square, Year Marquee, and Flagpole
      var towerTopY = h * 0.72
      var towerWidth = Math.min(w * 0.42, 168)
      var towerLeft = cx - towerWidth * 0.5
      var marqueeHeight = Math.max(38, h * 0.088)
      var marqueeY = towerTopY - marqueeHeight * 0.82
      var poleTop = h * 0.075
      var ballRadius = Math.max(24, Math.min(w * 0.125, h * 0.082))
      var poleBottom = marqueeY - 6
      var ballMinY = poleTop + ballRadius + 10
      var ballMaxY = poleBottom - ballRadius
      var ballY = ballMinY + (ballMaxY - ballMinY) * p

      // 6. One Times Square Tower + iconic glowing LED billboards
      var towerGrad = ctx.createLinearGradient(towerLeft, towerTopY, towerLeft + towerWidth, towerTopY)
      towerGrad.addColorStop(0.0, "#10182e")
      towerGrad.addColorStop(0.5, "#1b2847")
      towerGrad.addColorStop(1.0, "#0d1428")
      ctx.fillStyle = towerGrad
      ctx.fillRect(towerLeft, towerTopY, towerWidth, h - towerTopY)

      // Stepped crown pediment
      var crownW = towerWidth * 0.78
      ctx.fillStyle = "#16213d"
      ctx.fillRect(cx - crownW * 0.5, towerTopY - 12, crownW, 14)
      ctx.strokeStyle = "rgba(255, 215, 110, 0.30)"
      ctx.lineWidth = 1.2
      ctx.strokeRect(towerLeft + 0.5, towerTopY + 0.5, towerWidth - 1, h - towerTopY)

      // Glowing Times Square vertical stack of LED billboards on One Times Square
      var billboards = [
        { yOff: 0.03, hFrac: 0.055, c1: "#0ea5e9", c2: "#6366f1" },
        { yOff: 0.098, hFrac: 0.055, c1: "#ec4899", c2: "#f59e0b" },
        { yOff: 0.166, hFrac: 0.052, c1: "#10b981", c2: "#06b6d4" },
        { yOff: 0.230, hFrac: 0.045, c1: "#f59e0b", c2: "#ef4444" }
      ]
      var bbInset = towerWidth * 0.11
      for (var bbi = 0; bbi < billboards.length; bbi++) {
        var bb = billboards[bbi]
        var bby = towerTopY + h * bb.yOff
        var bbh = h * bb.hFrac
        var bbw = towerWidth - bbInset * 2
        if (bby > h) continue
        var pulse = 0.76 + 0.24 * Math.sin(t * 2.1 + bbi * 1.4)
        var bbg = ctx.createLinearGradient(towerLeft + bbInset, bby, towerLeft + bbInset + bbw, bby + bbh)
        bbg.addColorStop(0, bb.c1)
        bbg.addColorStop(1, bb.c2)
        ctx.save()
        ctx.globalAlpha = scene.celebrating ? Math.min(1.0, pulse * 0.95) : pulse * 0.65
        ctx.fillStyle = bbg
        ctx.fillRect(towerLeft + bbInset, bby, bbw, bbh)
        // Subtle scanlines inside billboard
        ctx.fillStyle = "rgba(255,255,255,0.22)"
        ctx.fillRect(towerLeft + bbInset + 4, bby + bbh * 0.32, bbw * 0.62, 2)
        ctx.fillRect(towerLeft + bbInset + 4, bby + bbh * 0.62, bbw * 0.42, 2)
        ctx.restore()
      }

      // 7. Flagpole mast + finial + 10-second marker rings + descent light beam
      // Finial top sphere & needle
      ctx.strokeStyle = "rgba(226, 232, 240, 0.75)"
      ctx.lineWidth = 2.2
      ctx.beginPath()
      ctx.moveTo(cx, poleTop - 16)
      ctx.lineTo(cx, poleTop)
      ctx.stroke()

      ctx.fillStyle = "#fde68a"
      ctx.beginPath()
      ctx.arc(cx, poleTop - 16, 3.2, 0, Math.PI * 2)
      ctx.fill()

      // Main metallic pole shaft
      var poleGrad = ctx.createLinearGradient(cx - 4, 0, cx + 4, 0)
      poleGrad.addColorStop(0.0, "#475569")
      poleGrad.addColorStop(0.5, "#e2e8f0")
      poleGrad.addColorStop(1.0, "#334155")
      ctx.fillStyle = poleGrad
      ctx.fillRect(cx - 3.5, poleTop, 7, poleBottom - poleTop)

      // Golden trail above the descending ball
      if (p > 0.005) {
        var trailGrad = ctx.createLinearGradient(0, poleTop, 0, ballY)
        trailGrad.addColorStop(0.0, "rgba(255, 209, 102, 0.08)")
        trailGrad.addColorStop(0.7, "rgba(255, 209, 102, 0.42)")
        trailGrad.addColorStop(1.0, "rgba(255, 244, 196, 0.92)")
        ctx.fillStyle = trailGrad
        ctx.fillRect(cx - 2.2, poleTop, 4.4, Math.max(0, ballY - poleTop))
      }

      // Subtle height ticks along flagpole (every 10s)
      for (var tick = 0; tick <= 6; tick++) {
        var tyTick = ballMinY + (ballMaxY - ballMinY) * (tick / 6.0)
        var passed = (tick / 6.0) <= p + 0.01
        ctx.strokeStyle = passed ? "rgba(255, 220, 125, 0.72)" : "rgba(148, 163, 184, 0.28)"
        ctx.lineWidth = tick === 5 || tick === 6 ? 1.8 : 1.2
        var tickHalf = tick === 5 ? 11 : 7
        ctx.beginPath()
        ctx.moveTo(cx - tickHalf, tyTick)
        ctx.lineTo(cx + tickHalf, tyTick)
        ctx.stroke()
      }

      // 8. Illuminated Year Marquee Sign (e.g. "2027") at the base of the flagpole
      var signW = Math.min(w * 0.62, Math.max(towerWidth * 1.18, 188))
      var signX = cx - signW * 0.5
      if (scene.celebrating) {
        var signBloom = ctx.createRadialGradient(cx, marqueeY + marqueeHeight * 0.5, 8, cx, marqueeY + marqueeHeight * 0.5, signW * 0.78)
        signBloom.addColorStop(0.0, "rgba(255, 226, 120, 0.58)")
        signBloom.addColorStop(0.55, "rgba(255, 174, 52, 0.22)")
        signBloom.addColorStop(1.0, "rgba(255, 174, 52, 0.0)")
        ctx.fillStyle = signBloom
        ctx.beginPath()
        ctx.arc(cx, marqueeY + marqueeHeight * 0.5, signW * 0.78, 0, Math.PI * 2)
        ctx.fill()
      }

      // Steel truss backing for the year sign
      ctx.fillStyle = scene.celebrating ? "rgba(24, 18, 8, 0.86)" : "rgba(10, 16, 32, 0.78)"
      ctx.strokeStyle = scene.celebrating ? "rgba(255, 215, 102, 0.85)" : "rgba(148, 163, 184, 0.25)"
      ctx.lineWidth = scene.celebrating ? 1.8 : 1.0
      ctx.beginPath()
      ctx.roundedRect(signX, marqueeY, signW, marqueeHeight, 7, 7)
      ctx.fill()
      ctx.stroke()

      // Year digits
      var yearStr = String(scene.yearNumber)
      var fontPx = Math.round(marqueeHeight * 0.72)
      ctx.font = "900 " + fontPx + "px \"" + scene.fontFamily + "\", sans-serif"
      ctx.textAlign = "center"
      ctx.textBaseline = "middle"
      if (scene.celebrating) {
        var bulbFlicker = 0.90 + 0.10 * Math.sin(t * 14.0)
        ctx.save()
        ctx.shadowColor = "#ffbf3c"
        ctx.shadowBlur = 18 * bulbFlicker
        ctx.fillStyle = "#fff8dc"
        ctx.fillText(yearStr, cx, marqueeY + marqueeHeight * 0.53)
        ctx.shadowBlur = 6
        ctx.fillStyle = "#ffd166"
        ctx.fillText(yearStr, cx, marqueeY + marqueeHeight * 0.53)
        ctx.restore()
      } else {
        // Unlit/dimly primed marquee bulbs while ball descends
        ctx.fillStyle = scene.finalTen ? "rgba(255, 214, 110, 0.42)" : "rgba(148, 163, 184, 0.26)"
        ctx.fillText(yearStr, cx, marqueeY + marqueeHeight * 0.53)
      }

      // 9. Expanding pulse ring on each spoken second (10..1) and midnight
      if (scene.pulsePhase < 1.0) {
        var ringAlpha = (1.0 - scene.pulsePhase) * (scene.celebrating ? 0.85 : 0.65)
        var ringR = ballRadius * (1.1 + scene.pulsePhase * (scene.celebrating ? 3.2 : 1.75))
        ctx.strokeStyle = "rgba(255, 224, 130," + ringAlpha.toFixed(3) + ")"
        ctx.lineWidth = (scene.celebrating ? 3.2 : 2.2) * (1.0 - scene.pulsePhase * 0.6)
        ctx.beginPath()
        ctx.arc(cx, ballY, ringR, 0, Math.PI * 2)
        ctx.stroke()
      }

      // 10. Radiant ambient halo around the Times Square Crystal Ball
      var haloBoost = scene.celebrating ? 1.55 : (scene.finalTen ? 1.28 : 1.0)
      var haloR = ballRadius * 2.55 * haloBoost
      var halo = ctx.createRadialGradient(cx, ballY, ballRadius * 0.3, cx, ballY, haloR)
      halo.addColorStop(0.0, scene.celebrating ? "rgba(255, 245, 195, 0.72)" : "rgba(255, 228, 155, 0.48)")
      halo.addColorStop(0.38, scene.finalTen || scene.celebrating ? "rgba(255, 180, 70, 0.28)" : "rgba(96, 165, 250, 0.20)")
      halo.addColorStop(1.0, "rgba(96, 165, 250, 0.0)")
      ctx.fillStyle = halo
      ctx.beginPath()
      ctx.arc(cx, ballY, haloR, 0, Math.PI * 2)
      ctx.fill()

      // 11. Waterford Crystal Geodesic Ball (rotating faceted LED panels!)
      ctx.save()
      ctx.beginPath()
      ctx.arc(cx, ballY, ballRadius, 0, Math.PI * 2)
      ctx.clip()

      // Luminous crystal core base
      var coreGrad = ctx.createRadialGradient(
        cx - ballRadius * 0.28, ballY - ballRadius * 0.28, ballRadius * 0.08,
        cx, ballY, ballRadius
      )
      coreGrad.addColorStop(0.0, "#ffffff")
      coreGrad.addColorStop(0.35, "#fef3c7")
      coreGrad.addColorStop(0.75, "#3b82f6")
      coreGrad.addColorStop(1.0, "#1e1b4b")
      ctx.fillStyle = coreGrad
      ctx.fillRect(cx - ballRadius, ballY - ballRadius, ballRadius * 2, ballRadius * 2)

      // 3D-projected geodesic triangular Waterford facets rotating smoothly
      var jewelPalette = [
        [255, 214, 102], // Gold
        [56, 189, 248],  // Sapphire
        [244, 63, 94],   // Ruby
        [52, 211, 153],  // Emerald
        [192, 132, 252], // Amethyst
        [255, 255, 255]  // Diamond White
      ]
      var latBands = 7
      var lonBands = 12
      var rotSpeed = scene.celebrating ? 1.15 : (scene.finalTen ? 0.85 : 0.48)
      var rot = t * rotSpeed

      for (var la = 0; la < latBands; la++) {
        var phi0 = -Math.PI * 0.5 + (la / latBands) * Math.PI
        var phi1 = -Math.PI * 0.5 + ((la + 1) / latBands) * Math.PI
        var phiMid = (phi0 + phi1) * 0.5

        for (var lo = 0; lo < lonBands; lo++) {
          var th0 = rot + (lo / lonBands) * Math.PI * 2
          var th1 = rot + ((lo + 1) / lonBands) * Math.PI * 2
          var thMid = (th0 + th1) * 0.5

          // Front hemisphere visibility check
          var zMid = Math.cos(phiMid) * Math.cos(thMid)
          if (zMid < -0.15) continue

          var x00 = cx + ballRadius * Math.cos(phi0) * Math.sin(th0)
          var y00 = ballY + ballRadius * Math.sin(phi0)
          var x10 = cx + ballRadius * Math.cos(phi0) * Math.sin(th1)
          var y10 = ballY + ballRadius * Math.sin(phi0)
          var x01 = cx + ballRadius * Math.cos(phi1) * Math.sin(th0)
          var y01 = ballY + ballRadius * Math.sin(phi1)
          var x11 = cx + ballRadius * Math.cos(phi1) * Math.sin(th1)
          var y11 = ballY + ballRadius * Math.sin(phi1)

          // Dynamic Times Square LED pattern shimmer
          var waveIdx = Math.floor((la * 2 + lo + t * (scene.finalTen ? 3.5 : 1.6)) % jewelPalette.length)
          if (waveIdx < 0) waveIdx += jewelPalette.length
          var rgb = jewelPalette[waveIdx]
          var sparkle = 0.5 + 0.5 * Math.sin(t * (scene.finalTen ? 7.5 : 3.8) + la * 2.3 + lo * 1.9)
          var shade = Math.max(0.22, Math.min(1.0, 0.35 + zMid * 0.65))
          var whiteMix = scene.celebrating ? (0.35 + 0.45 * sparkle) : (0.12 + 0.38 * sparkle)

          var cr = Math.round(rgb[0] + (255 - rgb[0]) * whiteMix)
          var cg = Math.round(rgb[1] + (255 - rgb[1]) * whiteMix)
          var cb = Math.round(rgb[2] + (255 - rgb[2]) * whiteMix)

          // Upper crystal triangle
          ctx.fillStyle = "rgba(" + cr + "," + cg + "," + cb + "," + (0.45 + 0.48 * shade).toFixed(2) + ")"
          ctx.beginPath()
          ctx.moveTo(x00, y00)
          ctx.lineTo(x10, y10)
          ctx.lineTo(x01, y01)
          ctx.closePath()
          ctx.fill()
          ctx.strokeStyle = "rgba(255, 255, 255, 0.34)"
          ctx.lineWidth = 0.7
          ctx.stroke()

          // Lower crystal triangle (slightly shifted tint for authentic faceted depth)
          var rgb2 = jewelPalette[(waveIdx + 1) % jewelPalette.length]
          var cr2 = Math.round(rgb2[0] + (255 - rgb2[0]) * (whiteMix * 0.75))
          var cg2 = Math.round(rgb2[1] + (255 - rgb2[1]) * (whiteMix * 0.75))
          var cb2 = Math.round(rgb2[2] + (255 - rgb2[2]) * (whiteMix * 0.75))
          ctx.fillStyle = "rgba(" + cr2 + "," + cg2 + "," + cb2 + "," + (0.40 + 0.45 * shade).toFixed(2) + ")"
          ctx.beginPath()
          ctx.moveTo(x10, y10)
          ctx.lineTo(x11, y11)
          ctx.lineTo(x01, y01)
          ctx.closePath()
          ctx.fill()
          ctx.stroke()
        }
      }

      // Glossy specular sheen on upper-left of the sphere
      var spec = ctx.createRadialGradient(
        cx - ballRadius * 0.34, ballY - ballRadius * 0.34, 0,
        cx - ballRadius * 0.34, ballY - ballRadius * 0.34, ballRadius * 0.72
      )
      spec.addColorStop(0.0, "rgba(255, 255, 255, 0.78)")
      spec.addColorStop(0.45, "rgba(255, 255, 255, 0.16)")
      spec.addColorStop(1.0, "rgba(255, 255, 255, 0.0)")
      ctx.fillStyle = spec
      ctx.fillRect(cx - ballRadius, ballY - ballRadius, ballRadius * 2, ballRadius * 2)
      ctx.restore()

      // Crisp crystal outer rim
      ctx.strokeStyle = scene.celebrating ? "rgba(255, 245, 200, 0.95)" : "rgba(255, 255, 255, 0.72)"
      ctx.lineWidth = 1.6
      ctx.beginPath()
      ctx.arc(cx, ballY, ballRadius, 0, Math.PI * 2)
      ctx.stroke()

      // 12. 4-point diamond star glints around the ball
      var glints = 5
      for (var gi = 0; gi < glints; gi++) {
        var gAngle = t * 0.7 + gi * (Math.PI * 2 / glints)
        var gDist = ballRadius * (0.58 + 0.45 * ((gi % 2 === 0) ? 1 : 0.7))
        var gx = cx + Math.cos(gAngle) * gDist
        var gy = ballY + Math.sin(gAngle) * gDist
        var gPulse = Math.max(0, Math.sin(t * 4.2 + gi * 1.9))
        if (gPulse > 0.25) {
          var gSize = (4.5 + 5.5 * gPulse) * (scene.celebrating ? 1.35 : 1.0)
          ctx.save()
          ctx.strokeStyle = "rgba(255, 255, 240," + (gPulse * 0.92).toFixed(2) + ")"
          ctx.lineWidth = 1.4
          ctx.beginPath()
          ctx.moveTo(gx - gSize, gy)
          ctx.lineTo(gx + gSize, gy)
          ctx.moveTo(gx, gy - gSize)
          ctx.lineTo(gx, gy + gSize)
          ctx.stroke()
          ctx.restore()
        }
      }

      // 13. Times Square confetti shower at midnight
      if (scene.celebrating && scene.confetti.length > 0) {
        for (var ci = 0; ci < scene.confetti.length; ci++) {
          var cf = scene.confetti[ci]
          var cfx = (cf.x + Math.sin(t * cf.swayFreq + cf.phase) * cf.swayAmp) * w
          var cfy = cf.y * h
          ctx.save()
          ctx.translate(cfx, cfy)
          ctx.rotate(t * 3.4 + cf.phase)
          ctx.fillStyle = cf.color
          ctx.globalAlpha = 0.90
          ctx.fillRect(-cf.w * 0.5, -cf.h * 0.5, cf.w, cf.h)
          ctx.restore()
        }
      }
    }
  }
}
