import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'audio.dart';
import 'lx_music.dart';
import 'models.dart';
import 'music_links.dart';
import 'recognition.dart';
import 'storage.dart';
import 'effects.dart';

class AppController extends ChangeNotifier {
  AppController(this.store, this.recognizer) {
    engine = store.setting('engine', 'parallel');
    if (engine == 'auto' ||
        !['parallel', 'netease', 'kugou', 'shazam'].contains(engine)) {
      engine = 'parallel';
    }
    interval = int.tryParse(store.setting('interval', '0')) ?? 0;
    if (interval < 0 || interval > 3600) interval = 0;
    notifications = store.setting('notifications', 'true') == 'true';
    acrylic = store.setting('acrylic', 'true') == 'true';
    deviceId = store.setting('device', '');
    lxAction = store.setting('lx_action', 'searchPlay');
    if (!LxMusicPlugin.supportedActions.contains(lxAction)) {
      lxAction = 'searchPlay';
    }
    lxPath = store.setting('lx_path', '');
    musicLinkOrder = parseMusicPlatformOrder(
      store.setting('music_links_order', ''),
    );
    musicLinkEnabled = parseMusicPlatformEnabled(
      store.setting('music_links_enabled', '__all__'),
    );
    floatingEnabled = store.setting('floating_enabled', 'true') == 'true';
    floatingX = int.tryParse(store.setting('floating_x', ''));
    floatingY = int.tryParse(store.setting('floating_y', ''));
    history = store.history();
    NativeAudio.channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'trayToggle':
          if (listening) {
            await stop();
          } else {
            await start();
          }
        case 'floatingPositionChanged':
          final args = call.arguments;
          if (args is Map) {
            final x = (args['x'] as num?)?.toInt();
            final y = (args['y'] as num?)?.toInt();
            if (x != null && y != null) {
              saveFloatingPosition(x, y);
            }
          }
        case 'floatingEnabledChanged':
          final value = call.arguments;
          if (value is bool) {
            floatingEnabled = value;
            store.saveSetting('floating_enabled', '$value');
            notifyListeners();
          }
      }
    });
  }
  final LocalStore store;
  final RecognitionService recognizer;
  final NativeAudio audio = NativeAudio();
  final LxMusicPlugin lxMusic = LxMusicPlugin();
  final MusicLinksService musicLinks = const MusicLinksService();
  List<MusicPlatform> musicLinkOrder = List<MusicPlatform>.from(
    MusicPlatform.defaultOrder,
  );
  Set<MusicPlatform> musicLinkEnabled = MusicPlatform.defaultOrder.toSet();
  bool floatingEnabled = true;
  int? floatingX;
  int? floatingY;
  String _lastFloatingKey = '';
  List<Map<String, String>> devices = [];
  List<HeardSong> history = [];
  List<Song> candidates = [];
  Map<String, String> engineNotes = {};
  final List<String> logs = [];
  String engine = 'auto',
      deviceId = '',
      lxAction = 'searchPlay',
      lxPath = '',
      status = '准备就绪',
      detail = '开启后，识别这台电脑正在播放的音乐。',
      deviceName = Platform.isWindows ? '系统默认输出设备' : '默认采集音源';
  LxEnvironmentStatus lxStatus = const LxEnvironmentStatus();
  String? lastError;
  int interval = 0;
  bool notifications = true, listening = false, busy = false, automatic = true;
  bool acrylic = true;
  double level = 0, bufferSeconds = 0;
  DateTime? lastRecognized;
  Timer? _timer;
  bool _polling = false;
  int _session = 0, _lastSequence = 0, _failures = 0;
  DateTime _next = DateTime.now(), _started = DateTime.now();
  String _lastNotified = '';
  DateTime? _notificationTime;
  bool get hasLatest => candidates.isNotEmpty;
  int get countdown {
    final remainingMs = _next.difference(DateTime.now()).inMilliseconds;
    if (remainingMs <= 0) return 0;
    return (remainingMs + 999) ~/ 1000;
  }
  void log(String text) {
    logs.insert(
      0,
      '${DateTime.now().toIso8601String().substring(11, 19)}  $text',
    );
    if (logs.length > 80) logs.removeLast();
  }

  Future<void> refreshDevices() async {
    try {
      devices = await audio.devices();
      if (deviceId.isNotEmpty && !devices.any((e) => e['id'] == deviceId)) {
        deviceId = '';
      }
      notifyListeners();
    } catch (e) {
      lastError = '无法读取输出设备：${friendlyError(e)}';
      notifyListeners();
    }
  }

  Future<void> start({bool auto = true}) async {
    if (listening) return;
    final token = ++_session;
    automatic = auto;
    listening = true;
    busy = false;
    lastError = null;
    _failures = 0;
    _lastSequence = 0;
    level = 0;
    bufferSeconds = 0;
    _started = DateTime.now();
    _next = _started;
    status = '正在连接系统声音';
    detail = Platform.isWindows
        ? '请在浏览器、播放器或其他应用中播放音乐。'
        : '请播放音乐，并在系统弹窗中授予音频采集权限。';
    notifyListeners();
    try {
      await audio.start(deviceId);
      if (token != _session) return;
      await NativeAudio.channel.invokeMethod('setListening', true);
      _timer = Timer.periodic(
        const Duration(milliseconds: 250),
        (_) => _poll(),
      );
      log(auto ? '已开启自动识曲' : '开始采集，准备识别一次');
    } catch (e) {
      await stop();
      lastError = friendlyError(e);
      status = '无法开始采集';
      notifyListeners();
    }
  }

  Future<void> stop() async {
    ++_session;
    _timer?.cancel();
    _timer = null;
    recognizer.cancel();
    listening = false;
    busy = false;
    level = 0;
    bufferSeconds = 0;
    await audio.stop();
    await NativeAudio.channel.invokeMethod('setListening', false);
    status = '已暂停';
    detail = '再次开启即可继续识别系统音乐。';
    log('已停止采集和识曲');
    notifyListeners();
  }

  Future<void> _poll() async {
    if (_polling || !listening) return;
    _polling = true;
    final token = _session;
    try {
      final info = await audio.status();
      if (token != _session) return;
      if (info.error.isNotEmpty) {
        await stop();
        lastError = '音频设备不可用，请检查输出设备后重新开始。\n${info.error}';
        status = '采集已停止';
        log(info.error);
        notifyListeners();
        return;
      }
      if (!info.running && DateTime.now().difference(_started).inSeconds > 8) {
        throw StateError('连接输出设备超时');
      }
      level = info.level;
      bufferSeconds = info.samples / 8000;
      if (info.device.isNotEmpty) deviceName = info.device;
      if (!busy) {
        if (bufferSeconds < 6) {
          status = '正在等待声音';
          detail = bufferSeconds > 0
              ? '已采集 ${bufferSeconds.floor().clamp(0, 6)} / 6 秒'
              : '请播放音乐；耳机和扬声器均可。';
        } else if (level < 0.0015) {
          status = '正在等待音乐';
          detail = '当前声音很轻或处于静音，暂不提交识别。';
        } else if (DateTime.now().isBefore(_next)) {
          status = '自动识曲中';
          detail = '音频采集完毕 · $countdown 秒后再次尝试识别';
        } else {
          status = '自动识曲中';
          detail = '音频采集完毕 · 即将再次识别';
        }
        if (info.samples >= 48000 &&
            info.sequence - _lastSequence >= 16000 &&
            !DateTime.now().isBefore(_next) &&
            level >= 0.0015) {
          final pcm = await audio.snapshot();
          if (token != _session) return;
          if (pcm.length >= 96000 && pcmRms(pcm) >= 0.0015) {
            _lastSequence = info.sequence;
            unawaited(_recognize(pcm, token));
          }
        }
      }
      notifyListeners();
    } catch (e) {
      if (token == _session) {
        await stop();
        lastError = friendlyError(e);
        notifyListeners();
      }
    } finally {
      _polling = false;
    }
  }

  Future<void> recognizeNow() async {
    if (busy) return;
    if (!listening) {
      await start(auto: false);
      return;
    }
    _next = DateTime.now();
    _lastSequence = 0;
    status = '准备立即识别';
    notifyListeners();
  }

  Future<void> recognizeFile([String? path]) async {
    if (busy) return;
    path ??= await NativeAudio.channel.invokeMethod<String>('chooseAudio');
    if (path == null) return;
    final token = _session;
    busy = true;
    status = '正在读取音频';
    lastError = null;
    notifyListeners();
    try {
      if (!path.startsWith('content://')) {
        final file = File(path);
        if (await file.length() > 100 * 1024 * 1024) {
          throw const FormatException('请选择小于 100 MB 的音频文件');
        }
      }
      final pcm = await audio.decodeFile(path);
      if (token != _session) return;
      busy = false;
      if (pcmRms(pcm) < 0.0015) {
        status = '音频接近静音';
        detail = '请选择包含清晰音乐的音频文件。';
        return;
      }
      await _recognize(pcm, token, fromFile: true);
    } catch (e) {
      if (token == _session) {
        lastError = friendlyError(e);
        status = '音频识别失败';
      }
    } finally {
      if (token == _session) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> _recognize(
    Uint8List pcm,
    int token, {
    bool fromFile = false,
  }) async {
    if (busy) return;
    busy = true;
    lastError = null;
    status = '正在识别';
    detail = fromFile ? '正在准备音频片段…' : '音频采集完毕 · 正在准备音频片段…';
    notifyListeners();
    try {
      final result = await recognizer.recognize(pcm, engine, (message) {
        if (token == _session) {
          detail = fromFile ? message : '音频采集完毕 · $message';
          notifyListeners();
        }
      });
      if (token != _session) return;
      for (final note in result.notes) {
        log(note);
      }
      if (result.songs.isNotEmpty) {
        candidates = result.songs;
        engineNotes = result.engineNotes;
        final song = candidates.first;
        final now = DateTime.now();
        store.remember(song, now);
        history = store.history();
        lastRecognized = now;
        _failures = 0;
        status = '识别成功';
        detail = '${song.title} · ${song.artist}';
        if (notifications &&
            (_lastNotified != song.identity ||
                _notificationTime == null ||
                now.difference(_notificationTime!).inMinutes >= 3)) {
          _lastNotified = song.identity;
          _notificationTime = now;
          unawaited(
            NativeAudio.channel
                .invokeMethod('notify', '${song.title}\n${song.artist}')
                .catchError((_) {}),
          );
        }
      } else {
        if (!hasLatest) {
          engineNotes = result.engineNotes;
        }
        final failed = result.notes.any((n) => !n.contains('无匹配'));
        _failures = failed ? (_failures + 1).clamp(0, 3) : 0;
        status = failed ? '本次请求未成功' : '暂未识别到歌曲';
        detail = failed ? '网络或识曲服务暂时不可用，将延长间隔后重试。' : '将继续检查后续片段，也可以切换识曲引擎。';
        if (failed) lastError = result.notes.join('\n');
      }
      final nextSeconds = _failures == 0
          ? interval
          : (math.max(interval, 5) * (1 << math.min(_failures, 10)))
              .clamp(interval, math.max(interval, 120))
              .toInt();
      _next = DateTime.now().add(Duration(seconds: nextSeconds));
    } catch (e) {
      if (token == _session) {
        lastError = friendlyError(e);
        status = '识曲暂时失败';
        detail = '请稍后重试。';
        _next = DateTime.now().add(const Duration(seconds: 40));
        log(lastError!);
      }
    } finally {
      if (token == _session) {
        busy = false;
        if (listening && !automatic && !fromFile) {
          final savedStatus = status, savedDetail = detail;
          await stop();
          status = savedStatus;
          detail = savedDetail;
        }
        notifyListeners();
      }
    }
  }

  void setEngine(String value) {
    engine = value;
    store.saveSetting('engine', value);
    notifyListeners();
  }

  void setInterval(int value) {
    interval = value.clamp(0, 3600);
    store.saveSetting('interval', '$interval');
    notifyListeners();
  }

  void setNotifications(bool value) {
    notifications = value;
    store.saveSetting('notifications', '$value');
    notifyListeners();
  }

  Future<void> setAcrylic(bool value) async {
    try {
      await WindowEffects.setAcrylic(value);
      acrylic = value;
      store.saveSetting('acrylic', '$value');
    } catch (e) {
      lastError = '当前环境无法切换模糊效果：${friendlyError(e)}';
    }
    notifyListeners();
  }

  void setDevice(String value) {
    deviceId = value;
    store.saveSetting('device', value);
    notifyListeners();
  }

  Future<void> refreshLxStatus() async {
    lxStatus = await lxMusic.checkEnvironment();
    notifyListeners();
  }

  void setLxAction(String value) {
    if (!LxMusicPlugin.supportedActions.contains(value)) return;
    lxAction = value;
    store.saveSetting('lx_action', value);
    notifyListeners();
  }

  void setLxPath(String value) {
    lxPath = value.trim();
    store.saveSetting('lx_path', lxPath);
    notifyListeners();
  }

  Future<void> chooseLxExecutable() async {
    final picked = await lxMusic.chooseExecutable();
    if (picked != null && picked.isNotEmpty) {
      setLxPath(picked);
      await refreshLxStatus();
    }
  }

  List<MusicPlatform> get visiblePlatforms => visibleMusicPlatforms(
    order: musicLinkOrder,
    enabled: musicLinkEnabled,
  );

  Map<String, Object?> floatingStatePayload() {
    if (busy) {
      return {
        'state': 'recognizing',
        'title': '正在识别',
        'subtitle': '正在匹配旋律…',
        'listening': listening,
      };
    }
    if (listening) {
      if (hasLatest && status == '识别成功') {
        final top = candidates.first;
        return {
          'state': 'matched',
          'title': top.title,
          'subtitle': top.artist.isEmpty ? '自动识曲中' : top.artist,
          'listening': true,
        };
      }
      final title = bufferSeconds < 6
          ? '采集中 ${bufferSeconds.floor().clamp(0, 6)}/6s'
          : (level < 0.0015 ? '等待音乐' : '自动识曲中');
      final subtitle = (countdown > 0 && bufferSeconds >= 6)
          ? '${countdown}s 后重试 · 点击暂停'
          : '左键暂停 · 右键菜单';
      return {
        'state': 'capturing',
        'title': title,
        'subtitle': subtitle,
        'listening': true,
      };
    }
    if (hasLatest && lastRecognized != null) {
      final top = candidates.first;
      return {
        'state': 'matched',
        'title': top.title,
        'subtitle': top.artist.isEmpty ? '左键开始识曲' : top.artist,
        'listening': false,
      };
    }
    return {
      'state': 'idle',
      'title': '聆汐 · 待机',
      'subtitle': '左键开始 · 右键菜单',
      'listening': false,
    };
  }

  Future<void> syncFloatingConfig({bool suppress = false}) async {
    if (!Platform.isWindows) return;
    try {
      await NativeAudio.channel.invokeMethod<void>('configureFloating', {
        'enabled': suppress ? false : floatingEnabled,
        'x': floatingX,
        'y': floatingY,
      });
      _lastFloatingKey = '';
      _syncFloatingState();
    } catch (_) {}
  }

  void _syncFloatingState() {
    if (!Platform.isWindows) return;
    final payload = floatingStatePayload();
    final key =
        '${payload['state']}|${payload['title']}|${payload['subtitle']}|${payload['listening']}';
    if (key == _lastFloatingKey) return;
    _lastFloatingKey = key;
    unawaited(
      NativeAudio.channel
          .invokeMethod<void>('updateFloatingState', payload)
          .catchError((_) {}),
    );
  }

  @override
  void notifyListeners() {
    _syncFloatingState();
    super.notifyListeners();
  }

  Future<void> setFloatingEnabled(bool value) async {
    floatingEnabled = value;
    store.saveSetting('floating_enabled', '$value');
    notifyListeners();
    if (Platform.isWindows) {
      try {
        await NativeAudio.channel.invokeMethod<void>('configureFloating', {
          'enabled': value,
          'x': floatingX,
          'y': floatingY,
        });
      } catch (_) {}
    }
  }

  void saveFloatingPosition(int x, int y) {
    floatingX = x;
    floatingY = y;
    store.saveSetting('floating_x', '$x');
    store.saveSetting('floating_y', '$y');
  }

  void setMusicLinkEnabled(MusicPlatform platform, bool enabled) {
    if (enabled) {
      musicLinkEnabled = {...musicLinkEnabled, platform};
    } else {
      musicLinkEnabled = Set<MusicPlatform>.from(musicLinkEnabled)
        ..remove(platform);
    }
    store.saveSetting(
      'music_links_enabled',
      encodeMusicPlatformEnabled(musicLinkEnabled),
    );
    notifyListeners();
  }

  void moveMusicLink(MusicPlatform platform, int delta) {
    final next = List<MusicPlatform>.from(musicLinkOrder);
    final index = next.indexOf(platform);
    if (index < 0) return;
    final target = (index + delta).clamp(0, next.length - 1);
    if (target == index) return;
    next.removeAt(index);
    next.insert(target, platform);
    musicLinkOrder = next;
    store.saveSetting('music_links_order', encodeMusicPlatformOrder(next));
    notifyListeners();
  }

  void resetMusicLinkOrder() {
    musicLinkOrder = List<MusicPlatform>.from(MusicPlatform.defaultOrder);
    musicLinkEnabled = MusicPlatform.defaultOrder.toSet();
    store.saveSetting(
      'music_links_order',
      encodeMusicPlatformOrder(musicLinkOrder),
    );
    store.saveSetting('music_links_enabled', '__all__');
    notifyListeners();
  }

  Future<MusicLaunchResult> openInMusicPlatform(
    Song song,
    MusicPlatform platform,
  ) async {
    final result = await musicLinks.openSong(song, platform);
    log(
      result.usedScheme
          ? '已通过客户端协议跳转${platform.name}：${song.title} - ${song.artist}'
          : '未检测到${platform.name}客户端，已打开网页搜索：${song.title} - ${song.artist}',
    );
    notifyListeners();
    return result;
  }

  Future<void> playInLxMusic(Song song, {String? action}) async {
    final selectedAction = action ?? lxAction;
    await lxMusic.openSong(
      song,
      action: selectedAction,
      customPath: lxPath,
      fallbackPath: lxStatus.schemeRegistered ? '' : lxStatus.detectedPath,
    );
    log('已推送至洛雪音乐（${LxMusicPlugin.actionLabel(selectedAction)}）：${song.title} - ${song.artist}');
    notifyListeners();
  }

  void clearHistory() {
    store.clearHistory();
    history = [];
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    recognizer.cancel();
    NativeAudio.channel.setMethodCallHandler(null);
    super.dispose();
  }
}
