import 'package:flutter/widgets.dart';

/// Everything the app says, side by side, so one is never changed without the
/// other.
class Words {
  const Words(this.arabic);
  final bool arabic;
  String _(String ar, String en) => arabic ? ar : en;

  String get home => _('الرئيسية', 'Home');
  String get search => _('بحث', 'Search');
  String get library => _('مكتبتك', 'Library');
  String get settings => _('الإعدادات', 'Settings');
  String get back => _('رجوع', 'Back');
  String get close => _('قفل', 'Close');
  String get more => _('خيارات أكتر', 'More options');
  String get undo => _('رجّعها', 'Undo');
  String get save => _('احفظ', 'Save');
  String get cancel => _('إلغاء', 'Cancel');
  String get retry => _('جرّب تاني', 'Try again');
  String get delete => _('امسح', 'Delete');

  // Home
  String get ask => _('أغنية أو مطرب أو playlist، أو الزق رابط', 'Songs, singers, playlists or a link');
  String chart(String country) => country == 'EG' ? _('الأكتر سماعًا في مصر', 'Most played in Egypt') : _('الأكتر سماعًا دلوقتي', 'Most played now');
  String like1(String song) => _('شبه «$song»', 'Like “$song”');
  String get allChart => _('القايمة كلها', 'See the whole chart');
  String get recent => _('سمعتها قريب', 'Played lately');
  String get given => _('مجانية، وبتشتغل والموبايل مقفول', 'Free, and they play with the phone locked');
  String get forYou => _('مختارة ليك', 'Made for you');
  String mixOf(String who) => _('ميكس $who', '$who mix');
  String get mixes => _('ميكسات على ذوقك', 'Mixes you’ll like');
  String get freshOf => _('جديد من مطربينك', 'New from your singers');
  String get mayLike => _('مطربين ممكن يعجبوك', 'Singers you may like');
  String get whoLike => _('مين بتحب تسمعه؟', 'Who do you like to hear?');
  String get whoLikeSub => _('اختار كام واحد وهنجهزلك أغاني على ذوقك.', 'Pick a few and we’ll find songs to your taste.');
  String get mostYours => _('أكتر حاجة سمعتها', 'Your most played');
  String get moods => _('على حسب مزاجك', 'For your mood');
  String get startLink => _('هات playlist عندك', 'Bring a playlist you have');
  String get startLinkSub => _('انسخ رابطها من أي تطبيق والزقه هنا', 'Copy its link from any app and paste it here');
  String get startPhone => _('شغّل الأغاني اللي على موبايلك', 'Play the music on your phone');
  String get startPhoneSub => _('هتلاقيها كلها في مكتبتك', 'It will all be in your library');
  String get noChart => _('القايمة مش بتفتح دلوقتي.', 'The chart isn’t loading right now.');
  String get offlineTitle => _('مفيش نت', 'You’re offline');
  String get offlineHome => _('اللي على موبايلك شغال عادي.', 'What’s on your phone still plays.');
  String get showOffline => _('ورّيني اللي على موبايلك', 'Show what’s on my phone');

  // Search
  String get all => _('الكل', 'All');
  String get songsTab => _('أغاني', 'Songs');
  String get singers => _('مطربين', 'Singers');
  String get albums => _('ألبومات', 'Albums');
  String get listsTab => _('Playlists', 'Playlists');
  String get keepable => _('تتنزّل', 'Can be saved');
  String get singer => _('مطرب', 'Singer');
  String allSongs(int n) => _('كل الأغاني ($n)', 'All songs ($n)');
  String get songsHead => _('أغاني', 'Songs');
  String get lastSearches => _('آخر حاجات دوّرت عليها', 'Recent searches');
  String get forget => _('امسحهم', 'Clear');
  String nothing(String q) => _('مفيش حاجة باسم «$q»', 'Nothing found for “$q”');
  String get nothingSub => _('جرّب اسم الأغنية لوحده، أو اسم المطرب.', 'Try only the song’s name, or the singer’s.');
  String get nothingGiven => _('مفيش أغاني أصحابها سامحين بتنزيلها بالاسم ده. جرّب نوع زي jazz أو lofi.', 'No songs by that name are free to save. Try a kind of music, like jazz or lofi.');
  String get givenHint => _('هنا الأغاني اللي أصحابها سامحين بتنزيلها. اكتب نوع أو اسم.', 'Songs whose makers let you save them. Type a kind of music or a name.');
  String get cantReach => _('مش عارفين نوصل للنت. اتأكد من الاتصال وجرّب تاني.', 'Can’t reach the internet. Check your connection and try again.');
  String get busy => _('الخدمة زحمة دلوقتي. استنى شوية وجرّب تاني.', 'The service is busy. Wait a little and try again.');
  String get pasteFound => _('ده رابط. افتحه', 'That’s a link. Open it');

  // Library
  String get lists => _('Playlists', 'Playlists');
  String get onPhone => _('على موبايلك', 'On your phone');
  String get liked => _('المفضلة', 'Favourites');
  String get newList => _('playlist جديدة', 'New playlist');
  String get listName => _('اسم الـplaylist', 'Playlist name');
  String get keepList => _('ضيفها لمكتبتك', 'Add to your library');
  String get listKept => _('في مكتبتك', 'In your library');
  String get make => _('اعملها', 'Create');
  String get rename => _('غيّر الاسم', 'Rename');
  String get arrange => _('رتّب الأغاني', 'Change the order');
  String get done => _('تمام', 'Done');
  String get deleteList => _('امسح الـplaylist', 'Delete playlist');
  String deleted(String n) => _('اتمسحت «$n»', 'Deleted “$n”');
  String get bring => _('هات من رابط', 'Bring from a link');
  String get bringSub => _('من أي تطبيق أغاني', 'From any music app');
  String get findFiles => _('دوّر على الأغاني اللي على موبايلك', 'Find the music on your phone');
  String filesFound(int n) => n == 0 ? _('مفيش أغاني على موبايلك', 'No music found on your phone') : _('لقينا ${songs(n)} على موبايلك', 'Found ${songs(n)} on your phone');
  String get denied => _('محتاجين إذنك عشان نشوف الأغاني اللي على موبايلك.', 'We need your permission to see the music on your phone.');
  String get openSettings => _('افتح الإعدادات', 'Open settings');
  String get noLists => _('لسه مفيش playlists', 'No playlists yet');
  String get noListsSub => _('اعمل واحدة، أو دوّر على واحدة جاهزة، أو هات واحدة بالرابط.', 'Make one, search for one, or bring one by its link.');
  String get noLiked => _('دوس على القلب جنب أي أغنية وهتلاقيها هنا', 'Tap the heart on any song and it will be here');
  String get noSongs => _('لسه مفيش أغاني', 'No songs yet');
  String get noSongsSub => _('دوّر على أغنية وضيفها هنا.', 'Search for a song and add it here.');
  String get noPhone => _('مفيش أغاني على موبايلك لسه', 'Nothing on your phone yet');
  String get noPhoneSub => _('نزّل أغاني من تبويب «تتنزّل»، أو هات الأغاني اللي عندك.', 'Save songs from “Can be saved”, or bring in the ones you have.');
  String get noSingers => _('المطربين اللي بتسمعهم هيبقوا هنا', 'Singers you listen to will be here');

  // Counting
  String songs(int n) {
    if (!arabic) return n == 1 ? '1 song' : '$n songs';
    if (n == 0) return 'مفيش أغاني';
    if (n == 1) return 'أغنية واحدة';
    if (n == 2) return 'أغنيتين';
    final r = n % 100;
    return r >= 3 && r <= 10 ? '$n أغاني' : '$n أغنية';
  }

  String hours(int seconds) {
    final m = (seconds / 60).round(), h = m ~/ 60;
    if (h == 0) return _('$m دقيقة', '$m min');
    return _(h == 1 ? 'ساعة و${m % 60} دقيقة' : '$h ساعات و${m % 60} دقيقة', '$h h ${m % 60} min');
  }

  String size(int bytes) {
    final mb = bytes / 1048576;
    return mb >= 1000 ? _('${(mb / 1024).toStringAsFixed(1)} جيجا', '${(mb / 1024).toStringAsFixed(1)} GB') : _('${mb.round()} ميجا', '${mb.round()} MB');
  }

  // A list
  String get play => _('شغّل', 'Play');
  String get pause => _('وقّف', 'Pause');
  String get mix => _('عشوائي', 'Shuffle');
  String get unmix => _('رجّع الترتيب', 'Turn shuffle off');
  String get download => _('نزّل', 'Save to phone');
  String here(int n) => _('$n على موبايلك', '$n on your phone');
  String get allHere => _('كلها على موبايلك', 'all on your phone');
  String saving(int n) => _('بننزّل ${songs(n)}', 'Saving ${songs(n)}');
  String get cantSaveTitle => _('مش كل الأغاني بتنزل', 'Not every song can be saved');
  String cantSave(int can, int all) => can == 0
      ? _('أصحاب الأغاني دي مش سامحين بتنزيلها. هتشتغل عادي بالنت، ولو عندك ملفاتها على موبايلك هنشغّلها من غيره.', 'The owners of these songs don’t allow saving them. They play normally online, and if you have the files on your phone we’ll play those offline.')
      : _('بننزّل ${songs(can)} من ${songs(all)}. الباقي أصحابه مش سامحين بتنزيله، وهيشتغل بالنت.', 'Saving $can of ${songs(all)}. The owners of the rest don’t allow it, so those play online.');
  String get useMine => _('دوّر في ملفات موبايلي', 'Look in my phone’s files');
  String get top => _('أشهر الأغاني', 'Top songs');
  String get similar => _('أغاني شبهها', 'Songs like this');
  String get cantOpen => _('مش بتفتح دلوقتي', 'This isn’t opening right now');

  // A song
  String get like => _('ضيفها للمفضلة', 'Add to favourites');
  String get unlike => _('شيلها من المفضلة', 'Remove from favourites');
  String get addTo => _('ضيفها لـplaylist', 'Add to a playlist');
  String added(String l) => _('اتضافت لـ«$l»', 'Added to “$l”');
  String already(String l) => _('موجودة في «$l» من قبل', 'Already in “$l”');
  String get playNext => _('شغّلها بعد دي', 'Play next');
  String get willNext => _('هتشتغل بعد دي', 'Playing next');
  String get addLast => _('ضيفها لآخر الدور', 'Add to queue');
  String get willLast => _('اتضافت لآخر الدور', 'Added to queue');
  String get saveSong => _('نزّلها على موبايلك', 'Save to your phone');
  String get dropSong => _('امسحها من على موبايلك', 'Remove from your phone');
  String get dropped => _('اتمسحت من على موبايلك', 'Removed from your phone');
  String get stopSaving => _('وقّف التنزيل', 'Stop saving');
  String get notAllowed => _('صاحبها مش سامح بتنزيلها', 'Its owner doesn’t allow saving it');
  String get attach => _('عندك ملفها؟ ضيفه', 'Have the file? Add it');
  String get attached => _('تمام، هتشتغل من على موبايلك', 'Done. It plays from your phone now');
  String get toSinger => _('روح للمطرب', 'Go to singer');
  String get radio => _('شغّل أغاني شبهها', 'Play songs like this');
  String get star => _('ضيف المطرب للمفضلة', 'Add singer to favourites');
  String get otherVideo => _('الأغنية غلط؟ اختار غيرها', 'Wrong song? Choose another');
  String get share => _('شارك', 'Share');
  String get remove => _('شيلها من هنا', 'Remove from here');
  String get removed => _('اتشالت', 'Removed');
  String by(String who, String licence) => _('من $who، رخصة $licence', 'By $who, $licence');
  String get wifi => _('مستنية Wi-Fi', 'Waiting for Wi-Fi');
  String get waitNet => _('مستنية النت', 'Waiting for the internet');
  String get noRoom => _('مفيش مساحة', 'No space left');
  String get goneSong => _('مش موجودة عند صاحبها', 'Its owner took it down');
  String get inLine => _('في الدور', 'In line');
  String get noNetSong => _('محتاجة نت', 'Needs internet');

  // Playing
  String get nowPlaying => _('شغالة دلوقتي', 'Now playing');
  String get next => _('اللي بعدها', 'Next');
  String get before => _('اللي قبلها', 'Previous');
  String get place => _('مكانك في الأغنية', 'Position in song');
  String get againOff => _('التكرار مقفول', 'Repeat off');
  String get againAll => _('تكرار الكل', 'Repeat all');
  String get againOne => _('تكرار الأغنية', 'Repeat this song');
  String get lyrics => _('الكلمات', 'Lyrics');
  String get noLyrics => _('محدش كتب كلمات الأغنية دي لسه', 'Nobody has written these lyrics down yet');
  String get noWords => _('موسيقى من غير كلمات', 'Music without words');
  String get lyricsOffline => _('الكلمات محتاجة نت أول مرة', 'Lyrics need internet the first time');
  String get untimed => _('الكلمات دي مش متزامنة', 'These lyrics aren’t timed');
  String get follow => _('ارجع للسطر الحالي', 'Back to the current line');
  String get sooner => _('الكلمات متأخرة: قدّمها', 'Lyrics are late: move them up');
  String get later => _('الكلمات سابقة: أخّرها', 'Lyrics are early: hold them back');
  String shifted(double s) => s == 0 ? _('في وقتها', 'On time') : _('${s > 0 ? '+' : ''}$s ثانية', '${s > 0 ? '+' : ''}$s s');
  String get bigger => _('كلمات أكبر', 'Bigger lyrics');
  String get queue => _('الدور', 'Up next');
  String get queueEmpty => _('مفيش حاجة بعدها', 'Nothing after this');
  String get sleep => _('مؤقت النوم', 'Sleep timer');
  String minutes(int n) => _(n == 60 ? 'ساعة' : '$n دقيقة', n == 60 ? '1 hour' : '$n minutes');
  String get endOfSong => _('آخر الأغنية دي', 'End of this song');
  String get sleepOff => _('اقفل المؤقت', 'Turn timer off');
  String sleepAt(String t) => _('هتقف الساعة $t', 'Stops at $t');
  String get inStars => _('في المفضلة', 'In favourites');
  String get finding => _('بندوّر عليها', 'Finding it');

  // Choosing the video
  String get pickTitle => _('اختار الأغنية الكاملة', 'Choose the full song');
  String get pickWhy => _('مرة واحدة بس. بعدها هتشتغل كاملة على طول.', 'Only once. After that the full song plays straight away.');
  String get pickGo => _('دوّر عليها', 'Find it');
  String get pickShort => _('مش متاحة دلوقتي', 'Not available right now');
  String get wentOn => _('الأغنية دي مش متاحة، فكمّلنا باللي بعدها', 'That song isn’t available, so here’s the next one');
  String get pickNeeds => _('الأغنية دي مش متاحة دلوقتي.', 'This song isn’t available right now.');
  String get refused => _('الأغنية دي مش راضية تشتغل هنا.', 'This song won’t play here.');
  String get goneVideo => _('مش لاقيين الأغنية دي في مكانها.', 'This song isn’t where it was.');
  // The same reasons, for the strip.
  String get needsNetShort => _('محتاجة نت', 'Needs internet');
  String get needsScreenShort => _('وقفت لما خرجت', 'Stopped when you left');
  String get refusedShort => _('مش راضية تشتغل', 'Won’t play');
  String get goneShort => _('مش موجودة', 'Not there any more');
  String get needsNet => _('الأغنية دي محتاجة نت.', 'This song needs internet.');
  String get needsScreen => _('الأغنية دي بتشتغل والتطبيق مفتوح قدامك بس.', 'This song only plays while the app is open in front of you.');

  // Bringing a playlist
  String get bringTitle => _('افتح رابط', 'Open a link');
  String get bringHow => _('أغنية أو مطرب أو playlist من تطبيق تاني: دوس مشاركة، بعدين نسخ الرابط، والزقه هنا. الـplaylist لازم تكون عامة.', 'A song, singer or playlist from another app: tap Share, then Copy link, and paste it here. A playlist has to be public.');
  String get pasteHere => _('الزق الرابط هنا', 'Paste the link here');
  String get paste => _('الزق', 'Paste');
  String get orList => _('أو اكتب أسامي الأغاني، كل أغنية في سطر: الأغنية - المطرب', 'Or type the songs, one per line: song - singer');
  String get fetch => _('هاتها', 'Get it');
  String get notLink => _('مش لاقيين أغاني في الرابط ده.', 'We couldn’t find any music at that link.');
  String get goneList => _('الـplaylist دي مش عامة، أو اتمسحت.', 'That playlist is private, or it’s gone.');
  String get oddList => _('الموقع غيّر شكل صفحته ومش عارفين نقراها. ممكن تلزق أسامي الأغاني بدل الرابط.', 'The site changed its page and we can’t read it. You can paste the song names instead.');
  String get cut => _('الموقع بيدّي أول جزء بس من الـplaylists الطويلة.', 'The site only hands over the first part of long playlists.');
  String saved(String n) => _('اتحفظت «$n»', 'Saved “$n”');

  // Settings
  String get look => _('الشكل', 'Appearance');
  String get lookPhone => _('زي الموبايل', 'Same as phone');
  String get light => _('فاتح', 'Light');
  String get dark => _('غامق', 'Dark');
  String get language => _('اللغة', 'Language');
  String get saves => _('التنزيل', 'Saving');
  String get wifiOnly => _('نزّل على Wi-Fi بس', 'Only save on Wi-Fi');
  String get space => _('المساحة', 'Space used');
  String get offline => _('أغاني من غير نت', 'Songs for offline');
  String get offlineSub => _('بيحفظ لوحده على Wi-Fi الأغاني اللي بتسمعها كتير، وأغاني تانية لنفس المطربين، وبيجدّدها كل كام يوم. الأغاني اللي أصحابها سامحين بحفظها بس، ومعظم المشهور مش منها.', 'Saves the songs you play most by itself on Wi-Fi, and more by the same singers, and changes them every few days. Only songs whose makers allow it, which most famous ones don’t.');
  String get filled => _('اتحفظ لحد دلوقتي', 'Filled so far');
  String room(int mb) => mb == 0 ? _('مقفول', 'Off') : mb < 1024 ? _('$mb ميجا', '$mb MB') : _('${mb ~/ 1024} جيجا', '${mb ~/ 1024} GB');
  String get playing => _('التشغيل', 'Playback');
  String get goOn => _('كمّل على ذوقي', 'Keep playing to my taste');
  String get goOnSub => _('بعد ما الأغنية أو القايمة تخلص', 'After a song or a playlist ends');
  String get advanced => _('إعدادات متقدمة', 'Advanced');
  String get credits => _('الأغاني والكلمات منين', 'Where songs and lyrics come from');
  String get keyTitle => _('مفتاح البحث الكامل', 'Full search key');
  String get keyWhy => _('اختياري ومجاني، وبتجيبه من حسابك في Google. بيخلّي أغاني أكتر بكتير تشتغل كاملة من غير ما تختار. بيتحفظ على موبايلك بس.', 'Optional and free, from your own Google account. Many more songs then play in full without you choosing. It stays on your phone.');
  String get keyHow => _('إزاي تجيبه', 'How to get one');
  String get keyBad => _('ده مش شكل المفتاح.', 'That doesn’t look like a key.');
  String get keySaved => _('اتحفظ المفتاح', 'Key saved');
  String get shutTitle => _('سلطنة مش راضية تفتح', 'Saltana didn’t open');
  String get shutSub => _('جرّب تاني. لو فضلت كده، فضّي شوية مساحة على الموبايل وافتحها من جديد.', 'Try again. If it still won’t, free some space on the phone and open it again.');
  String newer(String v) => _('نسخة $v من سلطنة نزلت', 'Saltana $v is out');
  String get newerSub => _('نزّلها، ومكتبتك هتفضل زي ما هي', 'Download it. Your library stays as it is');
  String get hush => _('مش دلوقتي', 'Not now');
  String get versionName => _('النسخة', 'Version');
  String get report => _('في مشكلة؟', 'Something wrong?');
  String get reportSub => _('ابعت تفاصيلها للي عمل سلطنة', 'Send the details to whoever makes Saltana');
  String get privacy => _('الخصوصية', 'Privacy');
  String get privacyText => _(
    'مفيش حساب ولا إعلانات من عندنا، ومحدش بيتابعك. اللي بتسمعه وبتحبه وقوايمك محفوظين على موبايلك.\n\n'
        'لو النسخ الاحتياطي شغال على موبايلك، نسخة من مكتبتك بتتحفظ في حسابك إنت، عشان ترجعلك على موبايل جديد. ملفات الأغاني نفسها ومفتاح البحث مش بيتحفظوا فيها.\n\n'
        'عشان نلاقي الأغاني، الكلام اللي بتدوّر عليه واسم الأغنية بيروحوا للمواقع اللي في «الأغاني والكلمات منين». الأغاني اللي بتشتغل من YouTube بتشتغل بشروطه هو، وGoogle بتعرف إيه اللي اشتغل. ومرة في اليوم بنشوف لو في نسخة جديدة.\n\n'
        'لو مسحت سلطنة، كل اللي على الموبايل منها بيتمسح. النسخة الاحتياطية بتمسحها من إعدادات حسابك.',
    'No account, no ads of ours, and nobody follows what you do. What you play and like, and your playlists, are kept on your phone.\n\n'
        'If your phone’s own backup is on, a copy of your library is saved in your own account, so it comes back on a new phone. The songs themselves and your search key aren’t in it.\n\n'
        'To find songs, what you search for and the names of songs go to the places listed under “Where songs and lyrics come from”. Songs from YouTube play under YouTube’s terms, and Google knows what was played. Once a day the app looks for a new version.\n\n'
        'Remove Saltana and everything it kept on the phone goes too. The backup is deleted from your account’s own settings.',
  );
  String get licences => _('رخص البرامج المستخدمة', 'Software licences');
  String get about => _('عن سلطنة', 'About Saltana');
  String get aboutText => _(
    'البحث بيجمع نتايج Deezer وApple Music وAudius وJamendo وInternet Archive. الأغاني المشهورة بتشتغل من مشغّل YouTube الرسمي. التنزيل للأغاني اللي أصحابها سامحين بيه بس. الكلمات من LRCLIB، وبيانات المطربين من Wikidata.',
    'Search brings together Deezer, Apple Music, Audius, Jamendo and the Internet Archive. Well-known songs play in YouTube’s own player. Only songs whose makers allow it can be saved. Lyrics come from LRCLIB, and facts about singers from Wikidata.',
  );
}

class Worded extends InheritedWidget {
  const Worded({super.key, required this.words, required super.child});
  final Words words;
  @override
  bool updateShouldNotify(Worded o) => o.words.arabic != words.arabic;
}

extension WordsOf on BuildContext {
  Words get w => dependOnInheritedWidgetOfExactType<Worded>()?.words ?? const Words(true);
}

String clockTime(Duration d) {
  final s = d.inSeconds, h = s ~/ 3600, m = s % 3600 ~/ 60;
  final ss = '${s % 60}'.padLeft(2, '0');
  return h > 0 ? '$h:${'$m'.padLeft(2, '0')}:$ss' : '$m:$ss';
}

/// A name in whichever language it's in, kept to the side the page starts on.
class Named extends StatelessWidget {
  const Named(this.text, {super.key, this.lines = 1, this.scaler, required this.style});
  final String text;
  final int lines;
  final TextScaler? scaler;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final page = Directionality.of(context);
    // An Arabic line that opens with an English name is still an Arabic line.
    final way = page == TextDirection.rtl && _arabic.hasMatch(text) ? page : wayOf(text, page);
    return Text(text, maxLines: lines, overflow: TextOverflow.ellipsis, textScaler: scaler, style: style, textDirection: way, textAlign: page == TextDirection.rtl ? TextAlign.right : TextAlign.left);
  }
}

final _arabic = RegExp('[\u0590-\u08FF\uFB1D-\uFEFC]');

/// Which way a line reads, by its own first strong letter.
TextDirection wayOf(String s, TextDirection otherwise) {
  for (final c in s.runes) {
    if (c >= 0x590 && c <= 0x8FF || c >= 0xFB1D && c <= 0xFEFC) return TextDirection.rtl;
    if (c >= 0x41 && c <= 0x5A || c >= 0x61 && c <= 0x7A || c >= 0xC0 && c <= 0x24F || c >= 0x370 && c < 0x590) return TextDirection.ltr;
  }
  return otherwise;
}
