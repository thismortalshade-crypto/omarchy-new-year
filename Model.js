.pragma library

var TOTAL_DROP_MS = 60000

function isNewYearsDay(now) {
  return now.getMonth() === 0 && now.getDate() === 1
}

function isNewYearsEve(now) {
  return now.getMonth() === 11 && now.getDate() === 31
}

// Year displayed on the Times Square marquee.
// On New Year's Day morning (Jan 1) keep celebrating the newly arrived year;
// on all other days point to the upcoming Jan 1.
function targetYear(now) {
  if (isNewYearsDay(now)) return now.getFullYear()
  return now.getFullYear() + 1
}

function nextNewYearDate(now) {
  return new Date(now.getFullYear() + 1, 0, 1, 0, 0, 0, 0)
}

function msUntilNewYear(now) {
  var diff = nextNewYearDate(now).getTime() - now.getTime()
  return diff > 0 ? diff : 0
}

function daysUntilNewYear(now) {
  if (isNewYearsDay(now)) return 0
  var startOfToday = new Date(now.getFullYear(), now.getMonth(), now.getDate(), 0, 0, 0, 0)
  var nextJan1 = new Date(now.getFullYear() + 1, 0, 1, 0, 0, 0, 0)
  return Math.max(0, Math.round((nextJan1.getTime() - startOfToday.getTime()) / 86400000))
}

function isInFinalMinute(now) {
  var ms = msUntilNewYear(now)
  return ms > 0 && ms <= TOTAL_DROP_MS
}

function pad2(n) {
  var v = Math.max(0, Math.floor(n))
  return v < 10 ? "0" + v : String(v)
}

function formatBreakdown(ms) {
  var totalSec = Math.max(0, Math.ceil(ms / 1000))
  var days = Math.floor(totalSec / 86400)
  var rem = totalSec % 86400
  var hours = Math.floor(rem / 3600)
  rem = rem % 3600
  var minutes = Math.floor(rem / 60)
  var seconds = rem % 60
  return {
    days: days,
    hours: hours,
    minutes: minutes,
    seconds: seconds,
    hms: pad2(hours) + ":" + pad2(minutes) + ":" + pad2(seconds)
  }
}

function displaySecond(remainingMs) {
  if (remainingMs <= 0) return 0
  return Math.min(60, Math.ceil(remainingMs / 1000))
}

function formatDropClock(remainingMs) {
  var sec = displaySecond(remainingMs)
  if (sec >= 60) return "01:00"
  return "00:" + pad2(sec)
}

// 0.0 at top of flagpole (60s left) -> 1.0 at bottom of flagpole (0s left)
function ballProgress(remainingMs, totalMs) {
  var span = totalMs > 0 ? totalMs : TOTAL_DROP_MS
  var clamped = Math.max(0, Math.min(span, remainingMs))
  return 1.0 - (clamped / span)
}

function voiceFolderFor(voiceId) {
  if (voiceId === "lessac") return "voice-lessac"
  return "voice-ryan"
}

function spokenTextFor(sec) {
  if (sec <= 0) return "Happy New Year!"
  var words = ["", "One!", "Two!", "Three!", "Four!", "Five!", "Six!", "Seven!", "Eight!", "Nine!", "Ten!"]
  return sec >= 1 && sec <= 10 ? words[sec] : ""
}

// Neutralize any HTML/markup tokens before handing dynamic strings to shared sinks.
function neutralizeMarkup(raw, maxLen) {
  var s = String(raw === undefined || raw === null ? "" : raw)
  s = s.replace(/[\r\n\t]+/g, " ").replace(/[<>]/g, "").trim()
  if (maxLen && s.length > maxLen) s = s.slice(0, maxLen)
  return s
}
