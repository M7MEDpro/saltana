# Saltana · سلطنة

One search box for music. Type a song, and it plays. No account, no server, no ads of its own, and no fee.

Android, Flutter. Arabic and English.

## What it does

- **One search.** Several public catalogues are asked at once and answered as one list, without repeats. Arabic and Latin spellings of the same name find each other.
- **Plays the whole song.** From the phone if it's there, then from artists who give their music away, then through YouTube's own player.
- **Offline.** Songs whose artists allow it can be saved, and so can everything already on the phone. A whole list saves with one tap.
- **Lyrics** that follow the song, and jump to any line you tap.
- **Playlists by link.** Paste or share a public Spotify, Apple Music, YouTube or Deezer link.
- Sleep timer, queue, play counts, light and dark, and controls on the lock screen.

## What it doesn't do

It doesn't save anything from YouTube or Spotify, and it doesn't play YouTube with the screen off: neither service allows it. YouTube's player is shown as it is, with nothing over it.

A public Spotify page lists at most 100 songs, and a YouTube playlist gives its latest 15 unless you add your own free YouTube key in the settings.

## Where things come from

| What | Where |
| --- | --- |
| Songs, artists, albums | Deezer, iTunes, Apple's charts |
| Free, full songs | Audius, Jamendo (through Openverse), Internet Archive netlabels |
| Famous songs | YouTube's embedded player |
| Lyrics | LRCLIB |
| Official videos | MusicBrainz, Wikidata |

## Run it

```
flutter pub get
flutter run
```

```
flutter test                          # logic and screens, no net needed
flutter test film/shots_test.dart     # a picture of every screen, in film/out
```

## How it's laid out

- `lib/data` – the catalogues, matching, ranking, the library, downloads
- `lib/player` – the queue, the sound, the video deck, the lock screen
- `lib/core` – the look: colours, icons, motion, words in both languages
- `lib/screens` – what you see

Fonts: IBM Plex Sans, IBM Plex Sans Arabic and Marhey, under the SIL Open Font License.
