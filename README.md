<p align="center"><img src="Lyricist/Support/Assets.xcassets/AppIcon.appiconset/icon-256.png" width="112" alt=""></p>
<h1 align="center">Lyricist</h1>
<p align="center">A beautiful, minimal music player for Spotify on your Mac.</p>

![DEEP IN THE WATER playing: the cover in the middle, its blue-green and gold in the background and the glow, the song's name at the bottom left](docs/album.webp)

The background and the glow take their colors from the album cover. A new album, new colors.

<p align="center">
  <img src="docs/colors-1.webp" width="32%" alt="BANDIT: a brown and rust background from the cover">
  <img src="docs/colors-2.webp" width="32%" alt="Kill Bill: a blue background from the cover">
  <img src="docs/colors-3.webp" width="32%" alt="War Hero: a gray background from the cover">
</p>

The edges glow with the beat.

## Turn on the lyrics

![A song in Lyricist: the cover on the left, the lyrics on the right, a ribbon of light around the edge](docs/stage.webp)

Press play in Spotify. The words light up as they are sung. Press L to show or hide them.

There is no account to make and nothing to log in to.

## Make it yours

![Settings open beside the song](docs/settings.webp)

Pick how the words light up, the background, and the glow: six shapes and four ways to move, with the music or quietly by itself. Every change shows on the song that is playing.

The button at the top right switches between cover and lyrics, lyrics alone, cover alone, or only the song's name.

## Bring your playlists

![A playlist link pasted into the search, added, and waiting on the shelf with the others](docs/playlist.webp)

Paste a playlist link into the search and add it. Songs you add in Spotify show up here too.

## Install

You need a Mac with Apple silicon, macOS 15 or later, and the Spotify app.

1. [Download Lyricist](https://github.com/SaarthurR/lyricist/releases/latest/download/Lyricist.dmg), open it, and drag Lyricist to Applications.
2. Open Lyricist from Applications. macOS blocks it the first time, because it isn't notarized by Apple. The message only offers Done and Move to Trash: click **Done**.
3. Open System Settings > Privacy & Security and scroll down to Security. Next to "Lyricist was blocked", click **Open Anyway**, then confirm with your password.

No Open Anyway there? Try to open Lyricist once more, click Done, and look again. macOS only shows the button for a while after a blocked open.

After that it updates itself.

Or build it yourself with Xcode 26:

```sh
git clone https://github.com/SaarthurR/lyricist.git
cd lyricist
./install.sh
```

macOS asks two things the first time: to let Lyricist see what Spotify is playing, and to let the glow hear it. The sound is never recorded or saved.

## Shortcuts

| Key | Does |
|---|---|
| Space | Play or pause |
| ← → | Previous, next song |
| ↑ ↓ | Volume |
| S | Shuffle |
| L | Hide or show the lyrics |
| C | Hide or show the cover |
| A | Turn the cover over |
| P | Your playlists |
| ⌘ F | Search |
| ⌘ , | Settings |

Click a line to jump to it.

## Good to know

- Lyrics come from LRCLIB, NetEase, Kugou and QQ Music. The song's title, artist and album are sent to them to find a match.
- What you type into the search is sent to stats.fm, Apple and Deezer to find the song or album. Playlists are read from Spotify's public page, so they have to be public.
- Some albums have a cover that moves. Turn on Live covers in the settings to see it. It comes from Apple Music's public album page, so the artist and album are sent to Apple to find it.
- Pause the music or cover the window, and Lyricist all but stops working too, so it stays light on your Mac.
- Songs without word timing get an estimate from the length of each word.
- It looks for a new version on this project's web page every six hours. Nothing about you is sent.

## Credits

Lyricist grew out of [Lyric Fever](https://github.com/aviwadhwa2003/LyricFever) by Avi Wadhwa. If you want lyrics in your menu bar, Apple Music or translations, use that. Everyone else whose work is in here is listed in [licenses](licenses/README.md).

MIT licensed, except the files marked MPL 2.0. "War Hero", "DEEP IN THE WATER" and "BANDIT" and their covers, shown in the pictures and on the web page, belong to Don Toliver and his label, "Kill Bill" and its cover to SZA and her label. The playlist covers belong to Spotify and the artists on them. Not affiliated with Spotify.
