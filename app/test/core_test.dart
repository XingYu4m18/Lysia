import 'dart:async';
import 'dart:convert';
import 'dart:ffi' hide Size;
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqlite3/open.dart';
import 'package:tingjian/audio.dart';
import 'package:tingjian/controller.dart';
import 'package:tingjian/fingerprint.dart';
import 'package:tingjian/lx_music.dart';
import 'package:tingjian/main.dart';
import 'package:tingjian/models.dart';
import 'package:tingjian/music_links.dart';
import 'package:tingjian/recognition.dart';
import 'package:tingjian/shazam.dart';
import 'package:tingjian/storage.dart';

const sampleSong = Song(
  title: '测试歌曲',
  artist: '测试歌手',
  engine: 'netease',
  trackId: '123',
);

class FakeRecognizer extends RecognitionService {
  FakeRecognizer() : super(Fingerprinter('unused'));
  int fallbackCalls = 0;
  Future<List<Song>> Function()? first;
  Future<List<Song>> Function()? second;
  Future<List<Song>> Function()? third;
  @override
  Future<List<Song>> netease(Uint8List pcm) =>
      first?.call() ?? Future.value([]);
  @override
  Future<List<Song>> kugou(Uint8List pcm) async {
    fallbackCalls++;
    return await (second?.call() ?? Future.value([sampleSong]));
  }
  @override
  Future<List<Song>> shazam(Uint8List pcm) =>
      third?.call() ?? Future.value([]);
}

Uint8List wave({int rate = 16000, int seconds = 6}) {
  final bytes = Uint8List(44 + rate * seconds * 2);
  final data = ByteData.sublistView(bytes);
  void label(int start, String value) {
    bytes.setRange(start, start + value.length, value.codeUnits);
  }

  label(0, 'RIFF');
  data.setUint32(4, bytes.length - 8, Endian.little);
  label(8, 'WAVE');
  label(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  label(36, 'data');
  data.setUint32(40, bytes.length - 44, Endian.little);
  for (int i = 0; i < rate * seconds; i++) {
    data.setInt16(
      44 + i * 2,
      (sin(i * 2 * pi * 440 / rate) * 16000).round(),
      Endian.little,
    );
  }
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows) {
    open.overrideFor(
      OperatingSystem.windows,
      () => DynamicLibrary.open('winsqlite3.dll'),
    );
  }
  test(
    'WAV resampling preserves a six-second signal and rejects short/truncated files',
    () {
      final pcm = wavToPcm(wave());
      expect(pcm.length, 96000);
      expect(pcmRms(pcm), closeTo(0.345, 0.02));
      expect(() => wavToPcm(wave(seconds: 2)), throwsFormatException);
      expect(() => wavToPcm(wave().sublist(0, 60)), throwsFormatException);
      expect(pcmRms(Uint8List(96000)), 0);
    },
  );
  test('provider no-match payloads are empty, not successful song results', () {
    expect(
      parseNetease({
        'code': 200,
        'data': {'result': null},
      }),
      isEmpty,
    );
    expect(parseKugou({'status': 1, 'data': {}}), isEmpty);
    expect(parseShazam({'matches': [], 'track': null}), isEmpty);
    final shazamSongs = parseShazam({
      'track': {
        'key': '789',
        'title': 'Shazam Song',
        'subtitle': 'Shazam Artist',
        'url': 'https://www.shazam.com/track/789',
      },
    });
    expect(shazamSongs.length, 1);
    expect(shazamSongs.first.title, 'Shazam Song');
    expect(shazamSongs.first.engine, 'shazam');
    expect(shazamSongs.first.engineName, 'Shazam');
    final songs = parseNetease({
      'data': {
        'result': [
          {
            'song': {
              'id': 12,
              'name': 'Song',
              'artists': [
                {'name': 'Artist'},
              ],
              'album': {'name': 'Album'},
            },
          },
          {
            'song': {'id': 12, 'name': 'Song'},
          },
        ],
      },
    });
    expect(songs.length, 1);
    expect(songs.first.artist, 'Artist');
    expect(songs.first.url, 'https://music.163.com/song?id=12');
  });
  test(
    'parallel mode retains a successful provider when the other has no match or a network failure',
    () async {
      final fake = FakeRecognizer();
      expect(
        (await fake.recognize(Uint8List(10), 'auto', (_) {})).songs.length,
        1,
      );
      fake.first = () => Future.error(const SocketException('offline'));
      final batch = await fake.recognize(Uint8List(10), 'auto', (_) {});
      expect(batch.songs.length, 1);
      expect(batch.notes.first, contains('网络连接失败'));
      expect(fake.fallbackCalls, 2);
    },
  );
  test(
    'single engine selection and cancelled parallel results are respected',
    () async {
      final fake = FakeRecognizer();
      expect(
        (await fake.recognize(Uint8List(10), 'netease', (_) {})).songs,
        isEmpty,
      );
      expect(fake.fallbackCalls, 0);
      final pending = Completer<List<Song>>();
      fake.first = () => pending.future;
      final request = fake.recognize(Uint8List(10), 'auto', (_) {});
      fake.cancel();
      pending.complete([]);
      await expectLater(request, throwsStateError);
      expect(fake.fallbackCalls, 1);
    },
  );
  test(
    'parallel providers both start before either result completes',
    () async {
      final fake = FakeRecognizer();
      final a = Completer<List<Song>>(), b = Completer<List<Song>>();
      bool firstStarted = false, secondStarted = false, finished = false;
      fake.first = () {
        firstStarted = true;
        return a.future;
      };
      fake.second = () {
        secondStarted = true;
        return b.future;
      };
      final request = fake.recognize(Uint8List(10), 'parallel', (_) {}).then((
        result,
      ) {
        finished = true;
        return result;
      });
      expect(firstStarted, true);
      expect(secondStarted, true);
      b.complete([
        const Song(
          title: '来自酷狗',
          artist: '歌手',
          engine: 'kugou',
          trackId: '456',
        ),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(finished, false);
      a.complete([sampleSong]);
      final result = await request;
      expect(result.songs.map((s) => s.engine), ['netease', 'kugou']);
      expect(result.notes.length, 3);
    },
  );
  test(
    'portable migration preserves settings and history without changing the original',
    () {
      final root = Directory.systemTemp.createTempSync('shiyin-migrate-');
      final old = LocalStore('${root.path}/old');
      old.saveSetting('interval', '30');
      old.remember(sampleSong, DateTime(2026, 11, 15));
      old.close();
      final store = LocalStore('${root.path}/portable');
      store.importLegacy('${root.path}/old/lysia.sqlite');
      expect(store.setting('interval', '20'), '30');
      expect(store.history().single.song.title, sampleSong.title);
      store.clearHistory();
      store.close();
      final reopened = LocalStore('${root.path}/old');
      expect(reopened.history().length, 1);
      reopened.close();
      expect(File('${root.path}/portable/lysia.sqlite').existsSync(), true);
      root.deleteSync(recursive: true);
    },
  );
  test(
    'history merges consecutive matches, persists, and keeps later sessions separate',
    () {
      final temp = Directory.systemTemp.createTempSync('tingjian-test-');
      var store = LocalStore(temp.path);
      final now = DateTime(2026, 11, 15, 12);
      store.remember(sampleSong, now);
      store.remember(sampleSong, now.add(const Duration(seconds: 20)));
      expect(store.history().length, 1);
      expect(store.history().first.count, 2);
      store.saveSetting('engine', 'kugou');
      store.close();
      store = LocalStore(temp.path);
      expect(store.setting('engine', 'auto'), 'kugou');
      expect(store.history().first.count, 2);
      store.remember(sampleSong, now.add(const Duration(minutes: 8)));
      expect(store.history().length, 2);
      store.clearHistory();
      expect(store.history(), isEmpty);
      store.close();
      temp.deleteSync(recursive: true);
    },
  );
  test(
    'custom interval parses arbitrary seconds, clamps correctly, and persists',
    () {
      final temp = Directory.systemTemp.createTempSync('shiyin-interval-');
      final store = LocalStore(temp.path);
      final defaultController = AppController(store, FakeRecognizer());
      expect(defaultController.interval, 0);
      defaultController.dispose();
      store.saveSetting('interval', '45');
      final controller = AppController(store, FakeRecognizer());
      expect(controller.interval, 45);
      controller.setInterval(15);
      expect(controller.interval, 15);
      expect(store.setting('interval', '20'), '15');
      controller.setInterval(2);
      expect(controller.interval, 2);
      controller.setInterval(0);
      expect(controller.interval, 0);
      controller.setInterval(-5);
      expect(controller.interval, 0);
      controller.setInterval(5000);
      expect(controller.interval, 3600);
      controller.dispose();
      store.close();
      temp.deleteSync(recursive: true);
    },
  );
  testWidgets('dashboard, history and settings fit the minimum window size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final temp = Directory.systemTemp.createTempSync('tingjian-ui-test-');
    final store = LocalStore(temp.path);
    final controller = AppController(store, FakeRecognizer());
    controller.candidates = const [
      Song(
        title: '网易首曲',
        artist: '歌手A',
        engine: 'netease',
        trackId: '1',
        album: '专辑A',
        url: 'https://music.163.com/song?id=1',
      ),
      Song(
        title: '酷狗首曲',
        artist: '歌手B',
        engine: 'kugou',
        trackId: '2',
      ),
      Song(
        title: 'Shazam Track',
        artist: 'Artist C',
        engine: 'shazam',
        trackId: '3',
        url: 'https://www.shazam.com/track/3',
      ),
    ];
    final launched = <Map<dynamic, dynamic>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      NativeAudio.channel,
      (call) async {
        if (call.method == 'lxCheck') {
          return {'schemeRegistered': true, 'detectedPath': ''};
        }
        if (call.method == 'lxLaunch') {
          launched.add(call.arguments as Map<dynamic, dynamic>);
        }
        return null;
      },
    );
    await tester.pumpWidget(TingjianApp(controller: controller));
    await tester.pumpAndSettle();
    if (Platform.isWindows) {
      expect(find.text('开启自动识曲'), findsOneWidget);
      expect(find.text('聆听设置'), findsOneWidget);
      expect(find.text('查看运行记录'), findsOneWidget);
    } else {
      expect(find.text('连续识曲'), findsOneWidget);
    }
    expect(find.text('网易首曲'), findsOneWidget);
    expect(find.text('酷狗首曲'), findsOneWidget);
    expect(find.text('Shazam Track'), findsOneWidget);
    expect(find.text('洛雪播放'), findsNWidgets(3));
    expect(tester.takeException(), isNull);
    if (Platform.isWindows) {
      controller.listening = true;
      controller.status = '正在等待声音';
      controller.detail = '已采集 3 / 6 秒';
      controller.bufferSeconds = 3.5;
      await tester.pumpWidget(TingjianApp(controller: controller));
      await tester.pump();
      expect(find.text('暂停识曲'), findsOneWidget);
      expect(find.text('正在等待声音'), findsOneWidget);
      expect(find.text('已采集 3 / 6 秒'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
      controller.listening = false;
      controller.status = '准备就绪';
      controller.detail = '开启后，识别这台电脑正在播放的音乐。';
      controller.bufferSeconds = 0;
      await tester.pumpWidget(TingjianApp(controller: controller));
      await tester.pump();
    }
    await tester.ensureVisible(find.text('洛雪播放').at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('洛雪播放').at(1));
    await tester.pumpAndSettle();
    expect(launched.length, 1);
    expect(
      (launched.single['uri'] as String).startsWith(
        'lxmusic://music/searchPlay?data=',
      ),
      true,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('历史'));
    await tester.pumpAndSettle();
    expect(find.text('还没有识曲记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('三引擎并行'), findsOneWidget);
    expect(find.text('洛雪播放器插件'), findsOneWidget);
    expect(find.text('多平台音乐跳转'), findsOneWidget);
    if (Platform.isWindows) {
      expect(find.text('托盘悬浮状态窗'), findsOneWidget);
    }
    expect(find.textContaining('Spotify'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    store.close();
    temp.deleteSync(recursive: true);
  });
  test('music jump links cover exactly the 6 requested platforms without Spotify', () {
    expect(MusicPlatform.values.length, 6);
    expect(
      MusicPlatform.defaultOrder.map((p) => p.id).toList(),
      ['netease', 'qqmusic', 'apple', 'kuwo', 'kugou', 'soda'],
    );
    expect(
      MusicPlatform.values.any((p) => p.id.contains('spotify') || p.name.toLowerCase().contains('spotify')),
      false,
    );
    const neteaseSong = Song(
      title: '晴天 Live',
      artist: '周杰伦',
      engine: 'netease',
      trackId: '186016',
    );
    for (final platform in MusicPlatform.defaultOrder) {
      final target = buildMusicLaunchTarget(neteaseSong, platform);
      expect(target.schemeUris, isNotEmpty);
      expect(target.webUrl.startsWith('https://'), true);
      expect(target.webUrl.toLowerCase().contains('spotify'), false);
      for (final uri in target.schemeUris) {
        expect(uri.toLowerCase().contains('spotify'), false);
        expect(
          allowedMusicSchemes.any((prefix) => uri.toLowerCase().startsWith(prefix)),
          true,
          reason: 'Unexpected scheme for ${platform.id}: $uri',
        );
      }
    }
    final neteaseTarget = buildMusicLaunchTarget(neteaseSong, MusicPlatform.netease);
    expect(neteaseTarget.schemeUris.first, 'orpheus://song/186016/?autoplay=1');
    expect(neteaseTarget.webUrl, 'https://music.163.com/song?id=186016');

    const genericSong = Song(
      title: '夜曲',
      artist: '周杰伦',
      engine: 'kugou',
      trackId: 'abc',
    );
    final qq = buildMusicLaunchTarget(genericSong, MusicPlatform.qqmusic);
    expect(qq.webUrl, contains('y.qq.com/n/ryqq/search?w='));
    expect(qq.webUrl, contains(Uri.encodeComponent('夜曲 周杰伦')));
    final apple = buildMusicLaunchTarget(genericSong, MusicPlatform.apple);
    expect(apple.schemeUris.first, startsWith('music://music.apple.com/cn/search?term='));
    final kuwo = buildMusicLaunchTarget(genericSong, MusicPlatform.kuwo);
    expect(kuwo.webUrl, contains('kuwo.cn/search/list?key='));
    final kugou = buildMusicLaunchTarget(genericSong, MusicPlatform.kugou);
    expect(kugou.webUrl, contains('kugou.com/yy/html/search.html#searchType=song&searchKeyWord='));
    final soda = buildMusicLaunchTarget(genericSong, MusicPlatform.soda);
    expect(soda.schemeUris.first, startsWith('luna://search?keyword='));
    expect(soda.webUrl, 'https://music.douyin.com/qishui');

    expect(
      () => buildMusicLaunchTarget(
        const Song(title: '   ', artist: 'A', engine: 'kugou', trackId: '1'),
        MusicPlatform.qqmusic,
      ),
      throwsFormatException,
    );
  });
  test('music link ordering, visibility, and Spotify filtering persist properly', () {
    final parsed = parseMusicPlatformOrder('spotify,soda,qqmusic,invalid,qqmusic');
    expect(
      parsed.map((p) => p.id).toList(),
      ['soda', 'qqmusic', 'netease', 'apple', 'kuwo', 'kugou'],
    );
    expect(parseMusicPlatformEnabled('__all__').length, 6);
    expect(parseMusicPlatformEnabled('__none__'), isEmpty);
    expect(parseMusicPlatformEnabled('spotify,netease,soda'), {
      MusicPlatform.netease,
      MusicPlatform.soda,
    });

    final temp = Directory.systemTemp.createTempSync('lysia-links-pref-');
    final store = LocalStore(temp.path);
    final controller = AppController(store, FakeRecognizer());
    expect(controller.visiblePlatforms.length, 6);
    controller.moveMusicLink(MusicPlatform.soda, -5);
    expect(controller.musicLinkOrder.first, MusicPlatform.soda);
    controller.setMusicLinkEnabled(MusicPlatform.kuwo, false);
    expect(controller.visiblePlatforms.contains(MusicPlatform.kuwo), false);
    controller.dispose();

    final reopened = AppController(store, FakeRecognizer());
    expect(reopened.musicLinkOrder.first, MusicPlatform.soda);
    expect(reopened.musicLinkEnabled.contains(MusicPlatform.kuwo), false);
    reopened.resetMusicLinkOrder();
    expect(reopened.musicLinkOrder, MusicPlatform.defaultOrder);
    expect(reopened.visiblePlatforms.length, 6);
    reopened.dispose();
    store.close();
    temp.deleteSync(recursive: true);
  });
  test('music link launcher prefers scheme and automatically falls back to HTTPS web URL', () async {
    final target = buildMusicLaunchTarget(
      const Song(title: '晴天', artist: '周杰伦', engine: 'kugou', trackId: '1'),
      MusicPlatform.kugou,
    );
    final triedSchemes = <String>[];
    String? openedWeb;

    final schemeOk = await launchMusicTargetWithFallback(
      target,
      tryScheme: (uri) async {
        triedSchemes.add(uri);
        return uri.startsWith('kugouURL://');
      },
      openWeb: (url) async => openedWeb = url,
    );
    expect(schemeOk.usedScheme, true);
    expect(schemeOk.uri, startsWith('kugouURL://'));
    expect(triedSchemes.length, 2);
    expect(openedWeb, isNull);

    triedSchemes.clear();
    final webFallback = await launchMusicTargetWithFallback(
      target,
      tryScheme: (uri) async {
        triedSchemes.add(uri);
        throw StateError('not installed');
      },
      openWeb: (url) async => openedWeb = url,
    );
    expect(webFallback.usedScheme, false);
    expect(webFallback.uri, target.webUrl);
    expect(openedWeb, target.webUrl);
  });
  test('floating widget settings and status payloads cover idle, capturing, recognizing, and matched', () {
    final temp = Directory.systemTemp.createTempSync('lysia-floating-');
    final store = LocalStore(temp.path);
    final controller = AppController(store, FakeRecognizer());
    expect(controller.floatingEnabled, true);
    expect(controller.floatingStatePayload()['state'], 'idle');

    controller.listening = true;
    controller.bufferSeconds = 3.2;
    expect(controller.floatingStatePayload()['state'], 'capturing');
    expect(controller.floatingStatePayload()['title'], '采集中 3/6s');

    controller.busy = true;
    expect(controller.floatingStatePayload()['state'], 'recognizing');

    controller.busy = false;
    controller.status = '识别成功';
    controller.candidates = const [sampleSong];
    controller.lastRecognized = DateTime(2026, 12, 29, 10);
    final matched = controller.floatingStatePayload();
    expect(matched['state'], 'matched');
    expect(matched['title'], sampleSong.title);
    expect(matched['subtitle'], sampleSong.artist);

    controller.saveFloatingPosition(120, 340);
    store.saveSetting('floating_enabled', 'false');
    controller.dispose();

    final reopened = AppController(store, FakeRecognizer());
    expect(reopened.floatingEnabled, false);
    expect(reopened.floatingX, 120);
    expect(reopened.floatingY, 340);
    reopened.dispose();
    store.close();
    temp.deleteSync(recursive: true);
  });
  test('Shazam signature generator produces valid data-uri signature', () {
    const rate = 8000;
    const seconds = 6;
    final pulsed = Uint8List(rate * seconds * 2);
    final pulsedView = ByteData.sublistView(pulsed);
    for (int i = 0; i < rate * seconds; i++) {
      final inBurst = (i % rate) < 1000;
      final sample = inBurst ? (sin(i * 2 * pi * 440 / rate) * 18000).round() : 0;
      pulsedView.setInt16(i * 2, sample, Endian.little);
    }

    final sig = generateShazamSignature(pulsed);
    expect(sig.startsWith('data:audio/vnd.shazam.sig;base64,'), true);
    final raw = base64Decode(sig.split(',').last);
    final header = ByteData.sublistView(raw);
    expect(raw.length, greaterThan(56));
    expect(header.getUint32(0, Endian.little), 0xcafe2580);
    expect(header.getUint32(8, Endian.little), raw.length - 48);
    expect(header.getUint32(12, Endian.little), 0x94119c00);
    expect(header.getUint32(40, Endian.little), pulsed.length + 16000 * 24 ~/ 100);
    expect(header.getUint32(48, Endian.little), 0x40000000);
    expect(header.getUint32(56, Endian.little), 0x60030040);

    int crc = 0xffffffff;
    for (int i = 8; i < raw.length; i++) {
      crc ^= raw[i];
      for (int bit = 0; bit < 8; bit++) {
        crc = (crc & 1) != 0 ? (0xedb88320 ^ (crc >>> 1)) : (crc >>> 1);
      }
    }
    expect(header.getUint32(4, Endian.little), (crc ^ 0xffffffff) & 0xffffffff);
  });
  test('LX Music plugin builds valid searchPlay and search Scheme URIs', () {
    const neteaseSong = Song(
      title: '晴天 Test',
      artist: '周杰伦',
      engine: 'netease',
      trackId: '186016',
      album: '叶惠美',
    );
    final playUri = buildLxMusicUri(neteaseSong);
    expect(playUri.startsWith('lxmusic://music/searchPlay?data='), true);
    expect(playUri.contains('+'), false);
    final decodedPlay = jsonDecode(
      Uri.decodeComponent(playUri.split('?data=').last),
    ) as Map<String, dynamic>;
    expect(decodedPlay['name'], '晴天 Test');
    expect(decodedPlay['singer'], '周杰伦');
    expect(decodedPlay['albumName'], '叶惠美');
    expect(decodedPlay.containsKey('playLater'), false);

    final laterUri = buildLxMusicUri(neteaseSong, action: 'playLater');
    final decodedLater = jsonDecode(
      Uri.decodeComponent(laterUri.split('?data=').last),
    ) as Map<String, dynamic>;
    expect(decodedLater['playLater'], true);

    final searchUri = buildLxMusicUri(neteaseSong, action: 'search');
    expect(searchUri.startsWith('lxmusic://music/search?data='), true);
    final decodedSearch = jsonDecode(
      Uri.decodeComponent(searchUri.split('?data=').last),
    ) as Map<String, dynamic>;
    expect(decodedSearch['keywords'], '晴天 Test 周杰伦');
    expect(decodedSearch['source'], 'wy');

    const shazamSong = Song(
      title: 'Yellow',
      artist: 'Coldplay',
      engine: 'shazam',
      trackId: '999',
    );
    final shazamSearch = buildLxMusicUri(shazamSong, action: 'search');
    final decodedShazam = jsonDecode(
      Uri.decodeComponent(shazamSearch.split('?data=').last),
    ) as Map<String, dynamic>;
    expect(decodedShazam.containsKey('source'), false);
    final longAlbumUri = buildLxMusicUri(
      Song(
        title: 'Track',
        artist: 'Artist',
        engine: 'kugou',
        trackId: '2',
        album: 'A' * 100,
      ),
    );
    final decodedLong = jsonDecode(
      Uri.decodeComponent(longAlbumUri.split('?data=').last),
    ) as Map<String, dynamic>;
    expect((decodedLong['albumName'] as String).length, 64);
    expect(
      () => buildLxMusicUri(
        const Song(title: '   ', artist: '', engine: 'kugou', trackId: '1'),
      ),
      throwsFormatException,
    );
  });
  testWidgets('mobile portrait layout renders cleanly without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final temp = Directory.systemTemp.createTempSync('tingjian-mobile-ui-');
    final store = LocalStore(temp.path);
    final controller = AppController(store, FakeRecognizer());
    controller.candidates = const [
      Song(title: '网易首曲', artist: '歌手A', engine: 'netease', trackId: '1'),
      Song(title: '酷狗首曲', artist: '歌手B', engine: 'kugou', trackId: '2'),
      Song(title: 'Shazam Track', artist: 'Artist C', engine: 'shazam', trackId: '3'),
    ];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      NativeAudio.channel,
      (call) async => null,
    );
    await tester.pumpWidget(TingjianApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('连续识曲'), findsOneWidget);
    expect(find.text('识别一次'), findsOneWidget);
    expect(find.text('导入音频'), findsOneWidget);
    expect(
      find.text(Platform.isWindows ? '系统默认输出' : '系统内录'),
      findsOneWidget,
    );
    expect(find.textContaining('记录 '), findsNothing);
    expect(find.text('洛雪播放'), findsNWidgets(3));
    expect(find.text('网易首曲'), findsOneWidget);
    expect(find.text('酷狗首曲'), findsOneWidget);
    expect(find.text('Shazam Track'), findsOneWidget);
    expect(tester.getBottomRight(find.text('Shazam Track')).dy, lessThanOrEqualTo(760));
    expect(tester.getBottomRight(find.text('洛雪播放').at(2)).dy, lessThanOrEqualTo(760));
    expect(tester.takeException(), isNull);

    controller.listening = true;
    controller.deviceName = '系统内录（Android 10+ 媒体音频）';
    controller.bufferSeconds = 3.5;
    controller.level = 0.0005;
    await tester.pumpWidget(TingjianApp(controller: controller));
    await tester.pump();
    expect(find.text('暂停识曲'), findsOneWidget);
    expect(find.text('已采集 3 / 6 秒'), findsOneWidget);
    expect(find.text('正在采集音频'), findsOneWidget);
    expect(find.text('系统内录'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.bufferSeconds = 6.0;
    await tester.pumpWidget(TingjianApp(controller: controller));
    await tester.pump();
    expect(find.text('音频采集完毕'), findsOneWidget);
    expect(find.text('音量小，不提交识别'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.busy = true;
    controller.level = 0.02;
    await tester.pumpWidget(TingjianApp(controller: controller));
    await tester.pump();
    expect(find.text('音频采集完毕'), findsOneWidget);
    expect(find.text('正在识别'), findsOneWidget);
    expect(tester.takeException(), isNull);
    controller.busy = false;
    controller.bufferSeconds = 12.0;
    await tester.pumpWidget(TingjianApp(controller: controller));
    await tester.pump();
    expect(find.text('音频采集完毕'), findsOneWidget);
    expect(find.text('即将再次识别'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('洛雪播放器插件'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    store.close();
    temp.deleteSync(recursive: true);
  });
}
