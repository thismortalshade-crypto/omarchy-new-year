# New Year's Eve Ball Drop

A bar widget and centered desktop overlay for the Omarchy shell that counts down the final 60 seconds to New Year's Day with an animated One Times Square descending ball, a natural spoken 10-second countdown, a **"Happy New Year!"** cheer at midnight, and a public-domain concert band recording of *Auld Lang Syne*.

![New Year's Eve Ball Drop preview](preview.png)

## Features

- **Automatic midnight drop:** Stays lightweight in the bar throughout the year and automatically opens the centered desktop overlay on **December 31 at 23:59:00** (can be toggled off in the panel).
- **Animated One Times Square scene:** Renders a midnight Manhattan skyline, sweeping searchlights, One Times Square LED billboards, an illuminated flagpole with 10-second ticks, a rotating Waterford-style geodesic crystal ball descending smoothly over 60 seconds, a glowing year marquee that ignites at `00:00`, and midnight fireworks and confetti (respecting `omarchy toggle animations`).
- **Natural spoken countdown:** Bundled high-quality Piper neural voice clips (`Lessac` and `Ryan`) speak `"10"` down to `"1"` on each exact second boundary and shout `"Happy New Year!"` at midnight—zero latency and no runtime downloads, plus an optional `espeak-ng` system fallback.
- **Public-domain *Auld Lang Syne*:** Plays automatically right after *"Happy New Year!"* using a loudness-normalized Opus encoding of the United States Air Force Heritage of America Band recording (Public Domain, via Wikimedia Commons).
- **On-demand previews & keyboard controls:** Click the bar icon to open the control panel (live countdown, **Preview 60s Drop**, **Quick 12s Test**, voice selector, volume slider, mute, and auto-trigger toggle). Right-click the bar icon for a quick 12-second preview or to stop/dismiss. While the overlay is open, press `Esc` (or click outside) to dismiss, `M` to mute, or `R` to replay.
- **Shell-native & offline:** Follows Omarchy themes, fonts, animations, and `i18n/en.json` translations, uses `Text.PlainText` throughout, makes zero network requests, and exposes IPC (`preview60`, `preview12`, `stop`, `state`).

## Dependencies

- `mpv` — plays the bundled local `.ogg` voice clips and *Auld Lang Syne* with `--no-config`, `--no-video`, `--ytdl=no`, `--load-scripts=no`, `--autoload-files=no`, `--access-references=no`, and `--load-unsafe-playlists=no`.
- `espeak-ng` *(optional)* — only used if you explicitly select the `System (espeak)` voice option.

Both are included in a standard Omarchy installation. No network access, elevated privileges, or background services are required.

## Install

```bash
omarchy plugin add https://github.com/thismortalshade-crypto/omarchy-new-year --enable
```

To place it in a specific bar section:

```bash
omarchy bar put io.github.thismortalshade-crypto.new-year --section right
```

## Configuration

Optional per-plugin settings can be configured in `~/.config/omarchy/shell.json` under `io.github.thismortalshade-crypto.new-year`:

| Setting | Type | Default | Description |
| --- | --- | --- | --- |
| `voice` | string (`"lessac"`, `"ryan"`, `"system"`) | `"lessac"` | Voice used for the 10-second countdown and midnight cheer. |
| `autoTrigger` | boolean | `true` | Automatically open the desktop overlay on December 31 at 23:59:00. |
| `volume` | integer (`0`–`100`) | `85` | Initial audio playback volume percentage. |

## Update

```bash
omarchy plugin update io.github.thismortalshade-crypto.new-year
```

## Remove

```bash
omarchy plugin remove io.github.thismortalshade-crypto.new-year
```

## Audio Attribution

- *Auld Lang Syne* (`assets/audio/auld_lang_syne.ogg`): Performed by the Concert Band of the United States Air Force Heritage of America Band (work of the U.S. Federal Government — Public Domain, sourced from [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Auld_Lang_Syne_-_Concert_Band_-_United_States_Air_Force_Heritage_of_America_Band.mp3)).
- Countdown voice clips (`assets/audio/voice-lessac/`, `assets/audio/voice-ryan/`): Pre-rendered locally with open-source [Piper TTS](https://github.com/rhasspy/piper) (`en_US-lessac-high` and `en_US-ryan-high`).

## License

MIT — see [LICENSE](LICENSE).
