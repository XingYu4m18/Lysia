import 'dart:convert';
import 'dart:io';
import 'audio.dart';
import 'models.dart';

class LxEnvironmentStatus {
  const LxEnvironmentStatus({
    this.schemeRegistered = false,
    this.detectedPath = '',
  });
  final bool schemeRegistered;
  final String detectedPath;
  bool get isAvailable => schemeRegistered || detectedPath.isNotEmpty;
}

String _trimField(String value, int maxLength) {
  final trimmed = value.trim();
  if (trimmed.length <= maxLength) return trimmed;
  return trimmed.substring(0, maxLength).trim();
}

String? _lxSourceForEngine(String engine) => switch (engine) {
  'netease' => 'wy',
  'kugou' => 'kg',
  _ => null,
};

/// Builds a `lxmusic://` Scheme URL for [song] following LX Music Desktop's
/// official Scheme URL specification (`music/searchPlay` or `music/search`).
String buildLxMusicUri(Song song, {String action = 'searchPlay'}) {
  final name = _trimField(song.title, 150);
  if (name.isEmpty) {
    throw const FormatException('歌曲名称为空，无法跳转洛雪播放');
  }
  final singer = _trimField(song.artist, 150);
  // LX Music Mobile limits albumName to 64 characters in dataVerify.
  final album = _trimField(song.album, 64);

  if (action == 'search') {
    final keywords = _trimField(
      singer.isEmpty ? name : '$name $singer',
      128,
    );
    final source = _lxSourceForEngine(song.engine);
    final payload = <String, Object?>{
      'keywords': keywords,
      'source': ?source,
    };
    return 'lxmusic://music/search?data=${Uri.encodeComponent(jsonEncode(payload))}';
  }

  final playLater = action == 'playLater';
  String encodePayload({required bool includeAlbum}) {
    final payload = <String, Object?>{
      'name': name,
      if (singer.isNotEmpty) 'singer': singer,
      if (includeAlbum && album.isNotEmpty) 'albumName': album,
      if (playLater) 'playLater': true,
    };
    return 'lxmusic://music/searchPlay?data=${Uri.encodeComponent(jsonEncode(payload))}';
  }

  final uri = encodePayload(includeAlbum: true);
  if (uri.length <= 1800) return uri;
  return encodePayload(includeAlbum: false);
}

class LxMusicPlugin {
  static const List<String> actions = ['searchPlay', 'playLater', 'search'];

  static List<String> get supportedActions =>
      Platform.isAndroid ? const ['searchPlay', 'playLater'] : actions;

  static String actionLabel(String action) => switch (action) {
    'playLater' => '添加到洛雪稍后播放',
    'search' => '仅打开洛雪搜索页',
    _ => '搜索并立即播放',
  };

  Future<LxEnvironmentStatus> checkEnvironment() async {
    try {
      final result = await NativeAudio.channel.invokeMethod<Map<dynamic, dynamic>>(
        'lxCheck',
      );
      if (result != null) {
        return LxEnvironmentStatus(
          schemeRegistered: result['schemeRegistered'] == true,
          detectedPath: (result['detectedPath'] as String?) ?? '',
        );
      }
    } catch (_) {}
    if (Platform.isWindows) {
      final candidates = [
        'C:\\Program Files\\lx-music-desktop\\lx-music-desktop.exe',
        'C:\\Program Files (x86)\\lx-music-desktop\\lx-music-desktop.exe',
        if (Platform.environment['LOCALAPPDATA'] != null)
          '${Platform.environment['LOCALAPPDATA']}\\Programs\\lx-music-desktop\\lx-music-desktop.exe',
      ];
      for (final candidate in candidates) {
        if (File(candidate).existsSync()) {
          return LxEnvironmentStatus(detectedPath: candidate);
        }
      }
    }
    return const LxEnvironmentStatus();
  }

  Future<String?> chooseExecutable() =>
      NativeAudio.channel.invokeMethod<String>('chooseLxExecutable');

  Future<void> openSong(
    Song song, {
    String action = 'searchPlay',
    String customPath = '',
    String fallbackPath = '',
  }) async {
    final effectiveAction = (Platform.isAndroid && action == 'search')
        ? 'searchPlay'
        : action;
    final uri = buildLxMusicUri(song, action: effectiveAction);
    final exePath = Platform.isWindows
        ? (customPath.trim().isNotEmpty
            ? customPath.trim()
            : fallbackPath.trim())
        : '';
    await NativeAudio.channel.invokeMethod('lxLaunch', {
      'uri': uri,
      'exePath': exePath,
    });
  }
}
