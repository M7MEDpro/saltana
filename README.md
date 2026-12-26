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

- **One search** for songs, singers, albums and playlists. Several public catalogues are asked at once and answered as one list, without repeats. Arabic and Latin spellings of the same name find each other, and so does "ma3ak".
- **Tap and it plays.** From the phone if the song is there, then from artists who give their music away, then through YouTube's own player. Always the whole song, never a sample. A song it can't find in full is passed over for the next one, with a word about it. The song's own menu lets you point one out by hand.
- **Goes on by itself.** Tap a song and the next ones go with it, picked by what you like, play and skip. After an album or a playlist the same happens at its end. With the phone locked it picks from songs that play that way.
- **Made for you.** Suggested songs, a mix for each favourite singer, new albums from them and singers like them. It's worked out on the phone from hearts, plays and skips; there's no profile on a server.
- **Favourites** for songs and singers, and twelve moods to pick from, filled with songs that play as soon as they're tapped.
- **Offline.** Songs whose artists allow it can be saved, and so can everything already on the phone. A whole list saves with one tap. The app also fills a room of its own on Wi-Fi, 250 MB unless you pick another size: the songs you play most that may be saved, then more by the same singers, looked at again every three days when the app is opened.
- **Lyrics** that follow the song, and jump to any line you tap.
- **Any link.** Paste or share a public song, album, singer or playlist from Spotify, Apple Music, YouTube or Deezer, or a song from SoundCloud or Genius.
- **Your library is looked after.** Every change is written so that a flat battery can't leave half of it, and the phone's own backup carries it to a new phone.
- **Tells you of a new version**, on the home page, once a day at most.
- Sleep timer, queue, light and dark, and controls on the lock screen.

## What it doesn't do

It doesn't save anything from YouTube or Spotify, and it doesn't play YouTube with the screen off: neither service allows it. The cover is what you look at. YouTube's player stays in sight next to it, at the smallest size YouTube allows, with nothing over it.

Not every song's full version is found by itself. In a check on 59 songs, 33 were: 17 of 19 well-known ones, and 16 of the 40 most played in Egypt that day. The great old names, like Umm Kulthum and Abdel Halim Hafez, are mostly missing. A song that isn't found looks faded in the search, and tapping it plays another one by the same singer when there is one. A free YouTube key, added in the settings, lets it search for the rest.

Playlists found by name come from Deezer's public ones. Spotify's open by their link. A public Spotify page lists at most 100 songs, and a YouTube playlist gives its latest 15 unless you add your own free YouTube key in the settings.

## Where things come from

| What | Where |
| --- | --- |
| Songs, artists, albums | Deezer, iTunes, Apple's charts |
| Free, full songs | Audius, Jamendo (through Openverse), Internet Archive netlabels |
| Famous songs | YouTube's embedded player |
| Lyrics | LRCLIB |
| Singers' and record labels' own channels | Wikidata and MusicBrainz, in a table that ships with the app |

## Privacy

No account and no server of its own. What the app keeps, and who it asks for what, is in [PRIVACY.md](PRIVACY.md). The same is in the app's settings.

## Run it

```
flutter pub get
flutter run
```

```
flutter test                          # logic and screens, no net needed
flutter test film/shots_test.dart     # a picture of every screen, in film/out
flutter test film/moods_test.dart     # refills the moods that ship with the app (asks the real catalogues)
flutter test --dart-define=MADE=true film/screens_test.dart   # the pictures above
flutter test --dart-define=MADE=true film/footage_test.dart   # the shots in the film (needs ffmpeg)
```

## How it's laid out

- `lib/data` – the catalogues, matching, ranking, the library, downloads
- `lib/player` – the queue, the sound, the video deck, the lock screen
- `lib/core` – the look: colours, icons, motion, words in both languages
- `lib/screens` – what you see

Fonts: IBM Plex Sans, IBM Plex Sans Arabic and Marhey, under the SIL Open Font License.

The checks run on every push. To build one that can be installed: `flutter build apk --release --target-platform android-arm,android-arm64`. It's signed with the key in `android/key.properties` if there is one, and with the debug key if not.

Tried on an Android emulator. The iOS folder is there, but it hasn't been run on an iPhone.
