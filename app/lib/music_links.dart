import 'package:flutter/services.dart';
import 'audio.dart';
import 'models.dart';

/// Supported external music platforms for quick jump links.
/// Intentionally excludes Spotify per product requirements.
enum MusicPlatform {
  netease(
    id: 'netease',
    name: '网易云音乐',
    shortName: '网易云',
    accentColorValue: 0xFFC20C0C,
    androidPackages: ['com.netease.cloudmusic'],
  ),
  qqmusic(
    id: 'qqmusic',
    name: 'QQ 音乐',
    shortName: 'QQ音乐',
    accentColorValue: 0xFF1E9B5F,
    androidPackages: ['com.tencent.qqmusic'],
  ),
  apple(
    id: 'apple',
    name: 'Apple Music',
    shortName: 'Apple',
    accentColorValue: 0xFFD63B59,
    androidPackages: ['com.apple.android.music'],
  ),
  kuwo(
    id: 'kuwo',
    name: '酷我音乐',
    shortName: '酷我',
    accentColorValue: 0xFFD19A00,
    androidPackages: ['cn.kuwo.player'],
  ),
  kugou(
    id: 'kugou',
    name: '酷狗音乐',
    shortName: '酷狗',
    accentColorValue: 0xFF0C8CF0,
    androidPackages: ['com.kugou.android', 'com.kugou.android.lite'],
  ),
  soda(
    id: 'soda',
    name: '汽水音乐',
    shortName: '汽水',
    accentColorValue: 0xFF14B8A6,
    androidPackages: ['com.luna.music'],
  );

  const MusicPlatform({
    required this.id,
    required this.name,
    required this.shortName,
    required this.accentColorValue,
    required this.androidPackages,
  });

  final String id;
  final String name;
  final String shortName;
  final int accentColorValue;
  final List<String> androidPackages;

  static const List<MusicPlatform> defaultOrder = [
    MusicPlatform.netease,
    MusicPlatform.qqmusic,
    MusicPlatform.apple,
    MusicPlatform.kuwo,
    MusicPlatform.kugou,
    MusicPlatform.soda,
  ];

  static MusicPlatform? fromId(String raw) {
    final normalized = raw.trim().toLowerCase();
    for (final platform in MusicPlatform.values) {
      if (platform.id == normalized) return platform;
    }
    return null;
  }
}

/// Allowed deep-link schemes passed to native platform launchers.
const List<String> allowedMusicSchemes = [
  'orpheus://',
  'orpheuswidget://',
  'qqmusic://',
  'music://',
  'kwplayer://',
  'kuwo://',
  'kugou://',
  'kugouurl://',
  'luna://',
  'qishui://',
];

class MusicLaunchTarget {
  const MusicLaunchTarget({
    required this.platform,
    required this.query,
    required this.schemeUris,
    required this.webUrl,
  });

  final MusicPlatform platform;
  final String query;
  final List<String> schemeUris;
  final String webUrl;

  Map<String, Object?> toChannelArgs() => {
    'schemeUris': schemeUris,
    'webUrl': webUrl,
    'androidPackages': platform.androidPackages,
  };
}

class MusicLaunchResult {
  const MusicLaunchResult({required this.mode, required this.uri});

  /// Either `'scheme'` (opened native app) or `'web'` (opened HTTPS fallback).
  final String mode;
  final String uri;

  bool get usedScheme => mode == 'scheme';
}

String _buildSearchQuery(Song song) {
  final title = song.title.trim();
  if (title.isEmpty) {
    throw const FormatException('歌曲名称为空，无法跳转播放平台');
  }
  final artist = song.artist.trim();
  final combined = artist.isEmpty ? title : '$title $artist';
  return combined.length <= 128 ? combined : combined.substring(0, 128).trim();
}

/// Parses a comma-separated platform order string, ignoring unknown IDs
/// (including removed platforms such as Spotify) and appending missing ones.
List<MusicPlatform> parseMusicPlatformOrder(String raw) {
  final result = <MusicPlatform>[];
  for (final token in raw.split(',')) {
    final platform = MusicPlatform.fromId(token);
    if (platform != null && !result.contains(platform)) {
      result.add(platform);
    }
  }
  for (final platform in MusicPlatform.defaultOrder) {
    if (!result.contains(platform)) result.add(platform);
  }
  return result;
}

String encodeMusicPlatformOrder(List<MusicPlatform> order) {
  final normalized = parseMusicPlatformOrder(order.map((p) => p.id).join(','));
  return normalized.map((p) => p.id).join(',');
}

/// Parses the persisted visibility setting.
/// Uses `'__all__'` sentinel for unset defaults so an intentionally empty set
/// remains distinct from a fresh install.
Set<MusicPlatform> parseMusicPlatformEnabled(String raw) {
  final trimmed = raw.trim();
  if (trimmed == '__all__') {
    return MusicPlatform.defaultOrder.toSet();
  }
  if (trimmed.isEmpty || trimmed == '__none__') {
    return <MusicPlatform>{};
  }
  final result = <MusicPlatform>{};
  for (final token in trimmed.split(',')) {
    final platform = MusicPlatform.fromId(token);
    if (platform != null) result.add(platform);
  }
  return result;
}

String encodeMusicPlatformEnabled(Set<MusicPlatform> enabled) {
  if (enabled.isEmpty) return '__none__';
  return MusicPlatform.defaultOrder
      .where(enabled.contains)
      .map((p) => p.id)
      .join(',');
}

MusicLaunchTarget buildMusicLaunchTarget(Song song, MusicPlatform platform) {
  final query = _buildSearchQuery(song);
  final encoded = Uri.encodeComponent(query);
  final numericNeteaseId =
      song.engine == 'netease' && RegExp(r'^\d+$').hasMatch(song.trackId.trim())
      ? song.trackId.trim()
      : null;
  final appleTrackUrl = song.url.trim().startsWith('https://music.apple.com/')
      ? song.url.trim()
      : null;

  return switch (platform) {
    MusicPlatform.netease => MusicLaunchTarget(
      platform: platform,
      query: query,
      schemeUris: [
        if (numericNeteaseId != null)
          'orpheus://song/$numericNeteaseId/?autoplay=1',
        'orpheus://search/s?q=$encoded',
      ],
      webUrl: numericNeteaseId != null
          ? 'https://music.163.com/song?id=$numericNeteaseId'
          : 'https://music.163.com/#/search/m/?s=$encoded',
    ),
    MusicPlatform.qqmusic => MusicLaunchTarget(
      platform: platform,
      query: query,
      schemeUris: [
        'qqmusic://qq.com/ui/search?k=$encoded',
        'qqmusic://search?keyword=$encoded',
      ],
      webUrl: 'https://y.qq.com/n/ryqq/search?w=$encoded',
    ),
    MusicPlatform.apple => MusicLaunchTarget(
      platform: platform,
      query: query,
      schemeUris: [
        if (appleTrackUrl != null)
          appleTrackUrl.replaceFirst('https://', 'music://'),
        'music://music.apple.com/cn/search?term=$encoded',
      ],
      webUrl: appleTrackUrl ?? 'https://music.apple.com/cn/search?term=$encoded',
    ),
    MusicPlatform.kuwo => MusicLaunchTarget(
      platform: platform,
      query: query,
      schemeUris: [
        'kwplayer://search?key=$encoded',
        'kuwo://search?key=$encoded',
      ],
      webUrl: 'https://www.kuwo.cn/search/list?key=$encoded',
    ),
    MusicPlatform.kugou => MusicLaunchTarget(
      platform: platform,
      query: query,
      schemeUris: [
        'kugou://search?keyword=$encoded',
        'kugouURL://search?keyword=$encoded',
      ],
      webUrl:
          'https://www.kugou.com/yy/html/search.html#searchType=song&searchKeyWord=$encoded',
    ),
    MusicPlatform.soda => MusicLaunchTarget(
      platform: platform,
      query: query,
      schemeUris: [
        'luna://search?keyword=$encoded',
        'qishui://search?keyword=$encoded',
      ],
      webUrl: 'https://music.douyin.com/qishui',
    ),
  };
}

List<MusicPlatform> visibleMusicPlatforms({
  required List<MusicPlatform> order,
  required Set<MusicPlatform> enabled,
}) => parseMusicPlatformOrder(
  order.map((p) => p.id).join(','),
).where(enabled.contains).toList();

List<MusicLaunchTarget> buildVisibleMusicTargets(
  Song song, {
  required List<MusicPlatform> order,
  required Set<MusicPlatform> enabled,
}) => visibleMusicPlatforms(
  order: order,
  enabled: enabled,
).map((p) => buildMusicLaunchTarget(song, p)).toList();

typedef ExternalSchemeLauncher = Future<bool> Function(String uri);
typedef ExternalWebLauncher = Future<void> Function(String url);

/// Attempts each deep-link scheme first and automatically falls back to
/// [MusicLaunchTarget.webUrl] if none succeeds.
Future<MusicLaunchResult> launchMusicTargetWithFallback(
  MusicLaunchTarget target, {
  required ExternalSchemeLauncher tryScheme,
  required ExternalWebLauncher openWeb,
}) async {
  for (final schemeUri in target.schemeUris) {
    try {
      final opened = await tryScheme(schemeUri);
      if (opened) {
        return MusicLaunchResult(mode: 'scheme', uri: schemeUri);
      }
    } catch (_) {
      // Try next scheme candidate before falling back to HTTPS web search.
    }
  }
  await openWeb(target.webUrl);
  return MusicLaunchResult(mode: 'web', uri: target.webUrl);
}

class MusicLinksService {
  const MusicLinksService({this.channel = NativeAudio.channel});

  final MethodChannel channel;

  Future<MusicLaunchResult> openSong(Song song, MusicPlatform platform) async {
    final target = buildMusicLaunchTarget(song, platform);
    try {
      final response = await channel.invokeMapMethod<dynamic, dynamic>(
        'launchExternal',
        target.toChannelArgs(),
      );
      if (response != null) {
        final mode = (response['mode'] as String?) ?? 'web';
        final uri = (response['uri'] as String?) ?? target.webUrl;
        return MusicLaunchResult(mode: mode, uri: uri);
      }
    } on MissingPluginException {
      // Fall through to openUrl fallback below.
    } on PlatformException catch (e) {
      if (e.code != 'NOT_FOUND' && e.code != 'OPEN_FAILED') rethrow;
    }
    await channel.invokeMethod<void>('openUrl', target.webUrl);
    return MusicLaunchResult(mode: 'web', uri: target.webUrl);
  }
}
