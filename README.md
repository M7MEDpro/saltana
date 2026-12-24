# Saltana · سلطنة

One search box for music. Type a song, and it plays. No account, no server, no ads of its own, and no fee.

Android, Flutter. Arabic and English.

<p align="center"><img src="media/preview.webp" alt="A singer's name is typed, one list comes back, and the player takes the colour of each cover" width="380"></p>

[Watch the film (30 seconds, with sound)](media/promo.mp4)

**[Download for Android](https://github.com/M7MEDpro/saltana/releases/latest)** (Android 7 or newer). Open the APK on the phone and allow the install when it asks.

<p>
  <img src="screens/home.png" width="24%" alt="Home: liked songs, playlists and what's most played">
  <img src="screens/playlist.png" width="24%" alt="A playlist, with the songs that are on the phone marked">
  <img src="screens/playing.png" width="24%" alt="The player, coloured from the cover">
  <img src="screens/lyrics.png" width="24%" alt="Lyrics in English and Arabic following the song">
</p>

The songs, singers, words and covers in the pictures and the film are invented, and so is the music.

*Saltana* is the Arabic word for being carried away by music. The letter held long in the name is how the app waits, pulls to refresh, and rests between verses.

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
flutter test --dart-define=MADE=true film/screens_test.dart   # the pictures above
flutter test --dart-define=MADE=true film/footage_test.dart   # the shots in the film (needs ffmpeg)
```

## How it's laid out

- `lib/data` – the catalogues, matching, ranking, the library, downloads
- `lib/player` – the queue, the sound, the video deck, the lock screen
- `lib/core` – the look: colours, icons, motion, words in both languages
- `lib/screens` – what you see

Fonts: IBM Plex Sans, IBM Plex Sans Arabic and Marhey, under the SIL Open Font License.

Tried on an Android emulator. The iOS folder is there, but it hasn't been run on an iPhone.
