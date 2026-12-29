import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'audio.dart';
import 'brand.dart';
import 'controller.dart';
import 'lx_music.dart';
import 'models.dart';
import 'music_links.dart';
import 'palette.dart';
import 'recognition.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.controller});
  final AppController controller;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  AppController get c => widget.controller;
  int page = 0;
  String search = '';
  late final TextEditingController _intervalController;
  late final FocusNode _intervalFocus;

  @override
  void initState() {
    super.initState();
    _intervalController = TextEditingController(text: '${c.interval}');
    _intervalFocus = FocusNode();
    _intervalFocus.addListener(() {
      if (!_intervalFocus.hasFocus) {
        _commitInterval();
      }
    });
  }

  @override
  void dispose() {
    _intervalController.dispose();
    _intervalFocus.dispose();
    super.dispose();
  }

  void _commitInterval() {
    final val = int.tryParse(_intervalController.text.trim());
    if (val != null) {
      final clamped = val.clamp(0, 3600);
      c.setInterval(clamped);
      _intervalController.text = '$clamped';
    } else {
      _intervalController.text = '${c.interval}';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_intervalFocus.hasFocus &&
        _intervalController.text != '${c.interval}') {
      _intervalController.text = '${c.interval}';
    }
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final compactWidth = MediaQuery.sizeOf(context).width < 560;
        return Scaffold(
          backgroundColor: c.acrylic ? const Color(0x52FFF9EE) : canvas,
          body: SafeArea(
            child: Column(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactWidth ? 12 : 26,
                    vertical: compactWidth ? 8 : 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(
                      alpha: c.acrylic ? 0.48 : 1.0,
                    ),
                    border: const Border(bottom: BorderSide(color: line)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: compactWidth ? 32 : 36,
                        height: compactWidth ? 32 : 36,
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(compactWidth ? 9 : 10),
                        ),
                        child: Icon(
                          Icons.graphic_eq_rounded,
                          color: Colors.white,
                          size: compactWidth ? 20 : 23,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: compactWidth ? 15 : 19,
                                fontWeight: FontWeight.w700,
                                letterSpacing: compactWidth ? 1 : 2,
                              ),
                            ),
                            if (!compactWidth) ...[
                              const SizedBox(height: 2),
                              const Text(
                                appEnglishName,
                                style: TextStyle(
                                  color: muted,
                                  fontSize: 10,
                                  letterSpacing: .7,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      ...[
                        ('识曲', Icons.radar_rounded),
                        ('历史', Icons.history_rounded),
                        ('设置', Icons.tune_rounded),
                      ].indexed.map(
                        (item) => Padding(
                          padding: EdgeInsets.only(left: compactWidth ? 2 : 5),
                          child: TextButton.icon(
                            onPressed: () => setState(() => page = item.$1),
                            style: TextButton.styleFrom(
                              foregroundColor: page == item.$1 ? accent : muted,
                              backgroundColor: page == item.$1
                                  ? const Color(0xFFF7E8D7)
                                  : Colors.transparent,
                              padding: EdgeInsets.symmetric(
                                horizontal: compactWidth ? 9 : 15,
                                vertical: compactWidth ? 8 : 13,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: Icon(item.$2.$2, size: compactWidth ? 15 : 17),
                            label: Text(
                              item.$2.$1,
                              style: TextStyle(fontSize: compactWidth ? 11 : 12),
                            ),
                          ),
                        ),
                      ),
                      if (Platform.isWindows) ...[
                        const SizedBox(width: 14),
                        IconButton(
                          tooltip: '退出$appName',
                          onPressed: () =>
                              NativeAudio.channel.invokeMethod('quit'),
                          icon: const Icon(
                            Icons.power_settings_new_rounded,
                            size: 18,
                            color: muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: compactWidth ? 12 : 24,
                      vertical: compactWidth ? 10 : 24,
                    ),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1080),
                        child: switch (page) {
                          0 => dashboard(compact: compactWidth),
                          1 => historyPage(),
                          _ => settingsPage(),
                        },
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    compactWidth ? 14 : 26,
                    0,
                    compactWidth ? 14 : 26,
                    12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        c.listening
                            ? Icons.hearing_rounded
                            : Icons.shield_outlined,
                        size: 13,
                        color: muted,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          Platform.isWindows
                              ? (c.listening
                                    ? '正在采集所选设备 · 关闭窗口后托盘继续运行'
                                    : '未采集系统声音 · 关闭窗口后留在托盘')
                              : (c.listening ? '正在采集音频片段' : '未采集音频'),
                          style: const TextStyle(color: muted, fontSize: 10),
                        ),
                      ),
                      const Text(
                        'v$appVersion',
                        style: TextStyle(color: muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  BoxDecoration surface({bool soft = false}) => BoxDecoration(
    color: soft
        ? const Color(0xFFF8EEDC).withValues(alpha: .75)
        : Colors.white.withValues(alpha: c.acrylic ? 0.78 : 1.0),
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: line),
  );
  Widget panel(
    Widget child, {
    bool soft = false,
    EdgeInsetsGeometry? padding,
  }) => Container(
    padding: padding ?? const EdgeInsets.all(19),
    decoration: surface(soft: soft),
    child: child,
  );
  Widget heading(String title, {String? subtitle, Widget? trailing}) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 11, color: muted, height: 1.6),
              ),
            ],
          ],
        ),
      ),
      ?trailing,
    ],
  );

  String _engineSummary({bool short = false}) => switch (c.engine) {
    'parallel' => short ? '三源并行' : '网易云 + 酷狗 + Shazam · 同时识别',
    'netease' => '仅网易云',
    'kugou' => '仅酷狗',
    'shazam' => '仅 Shazam',
    _ => c.engine,
  };

  String _deviceSummary() {
    final raw = c.listening && c.deviceName.isNotEmpty
        ? c.deviceName
        : c.deviceId.isEmpty
        ? (Platform.isWindows ? '系统默认输出' : '系统内录')
        : c.devices
                  .where((d) => d['id'] == c.deviceId)
                  .map((d) => d['name'])
                  .whereType<String>()
                  .firstOrNull ??
              '所选音源';
    return raw.replaceAll(RegExp(r'（[^）]*）|\([^)]*\)'), '').trim();
  }

  String _listeningStatusText() {
    if (c.busy) return '正在识别';
    if (c.bufferSeconds < 6) return '正在采集音频';
    if (c.level < 0.0015) return '音量小，不提交识别';
    if (!c.automatic) return '准备识别';
    return c.countdown > 0 ? '${c.countdown}秒后再次尝试识别' : '即将再次识别';
  }

  Widget _compactIconAction({
    required String tooltip,
    required IconData icon,
    required VoidCallback? onPressed,
    Color color = muted,
    double size = 16,
  }) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 28, height: 28),
    icon: Icon(icon, size: size, color: color),
  );

  Widget _metaChip(
    IconData icon,
    String label, {
    bool highlight = false,
    VoidCallback? onTap,
  }) {
    final color = highlight ? accent : muted;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            color: highlight ? accent : ink.withValues(alpha: 0.78),
            fontWeight: highlight ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ],
    );
    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
        child: content,
      ),
    );
  }

  Widget _topActionRow({required bool compact}) {
    if (c.listening) {
      final stopBtn = FilledButton.icon(
        onPressed: c.stop,
        style: FilledButton.styleFrom(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 11 : 14,
            vertical: compact ? 7 : 9,
          ),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: Icon(Icons.pause_rounded, size: compact ? 16 : 18),
        label: const Text('暂停识曲', style: TextStyle(fontSize: 12)),
      );
      final row = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          stopBtn,
          SizedBox(width: compact ? 10 : 14),
          Text(
            c.bufferSeconds < 6
                ? '已采集 ${c.bufferSeconds.floor().clamp(0, 6)} / 6 秒'
                : '音频采集完毕',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
          ),
          SizedBox(width: compact ? 8 : 14),
          Text(
            _listeningStatusText(),
            maxLines: 1,
            style: TextStyle(
              fontSize: 11.5,
              color: c.busy ? accent : muted,
              fontWeight: c.busy ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ],
      );
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: row,
      );
    }

    final primaryBtn = FilledButton.icon(
      onPressed: () => c.start(),
      style: FilledButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 11 : 14,
          vertical: compact ? 7 : 9,
        ),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(Icons.play_arrow_rounded, size: compact ? 16 : 18),
      label: const Text('连续识曲', style: TextStyle(fontSize: 12)),
    );
    final onceBtn = OutlinedButton.icon(
      onPressed: c.busy ? null : c.recognizeNow,
      style: OutlinedButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 10 : 12,
          vertical: compact ? 7 : 9,
        ),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(Icons.bolt_rounded, size: compact ? 15 : 17),
      label: const Text('识别一次', style: TextStyle(fontSize: 12)),
    );
    final importBtn = TextButton.icon(
      onPressed: c.busy ? null : () => c.recognizeFile(),
      style: TextButton.styleFrom(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 7 : 9,
        ),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      icon: Icon(Icons.audio_file_outlined, size: compact ? 15 : 17),
      label: const Text('导入音频', style: TextStyle(fontSize: 12)),
    );
    final row = Row(
      children: [
        primaryBtn,
        SizedBox(width: compact ? 6 : 10),
        onceBtn,
        SizedBox(width: compact ? 4 : 6),
        importBtn,
      ],
    );
    return compact
        ? FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: row,
          )
        : row;
  }

  Widget topControlCard({required bool compact}) {
    final lxReady = c.lxPath.isNotEmpty || c.lxStatus.isAvailable;
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _topActionRow(compact: compact),
          SizedBox(height: compact ? 8 : 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFF8EEDC).withValues(alpha: .75),
              borderRadius: BorderRadius.circular(8),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _metaChip(
                    Platform.isWindows
                        ? Icons.speaker_outlined
                        : Icons.graphic_eq_rounded,
                    _deviceSummary(),
                    onTap: () => setState(() => page = 2),
                  ),
                  const SizedBox(width: 12),
                  _metaChip(
                    Icons.schedule_rounded,
                    '${c.interval}秒',
                    onTap: () => setState(() => page = 2),
                  ),
                  const SizedBox(width: 12),
                  _metaChip(
                    Icons.radar_rounded,
                    _engineSummary(short: true),
                    onTap: () => setState(() => page = 2),
                  ),
                  const SizedBox(width: 12),
                  _metaChip(
                    Icons.play_circle_outline_rounded,
                    lxReady ? '洛雪已就绪' : '洛雪待配置',
                    highlight: lxReady,
                    onTap: () => setState(() => page = 2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      padding: compact
          ? const EdgeInsets.fromLTRB(12, 10, 12, 10)
          : const EdgeInsets.fromLTRB(16, 14, 16, 14),
    );
  }

  Widget desktopControlCard() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: c.listening ? const Color(0xFF699477) : honey,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                c.status,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(
              width: 84,
              height: 26,
              child: CustomPaint(
                painter: WavePainter(c.level, c.listening),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          c.detail,
          style: const TextStyle(color: muted, fontSize: 12, height: 1.6),
        ),
        const SizedBox(height: 15),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: () => c.listening ? c.stop() : c.start(),
              icon: Icon(
                c.listening ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 18,
              ),
              label: Text(
                c.listening ? '暂停识曲' : '开启自动识曲',
                style: const TextStyle(fontSize: 12),
              ),
            ),
            OutlinedButton.icon(
              onPressed: c.busy ? null : c.recognizeNow,
              icon: const Icon(Icons.bolt_rounded, size: 17),
              label: const Text('识别一次', style: TextStyle(fontSize: 12)),
            ),
            TextButton.icon(
              onPressed: c.busy ? null : () => c.recognizeFile(),
              icon: const Icon(Icons.audio_file_outlined, size: 17),
              label: const Text('导入音频', style: TextStyle(fontSize: 12)),
            ),
            Text(
              _engineSummary(),
              style: const TextStyle(color: muted, fontSize: 11),
            ),
          ],
        ),
        if (c.listening) ...[
          const SizedBox(height: 13),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: c.busy ? null : (c.bufferSeconds / 6).clamp(0, 1),
              minHeight: 2,
              color: honey,
              backgroundColor: line,
            ),
          ),
        ],
      ],
    ),
  );

  Widget quickPanel() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          '聆听设置',
          trailing: IconButton(
            tooltip: '偏好设置',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => page = 2),
            icon: const Icon(Icons.tune_rounded, size: 17, color: muted),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          c.listening
              ? c.deviceName
              : c.deviceId.isEmpty
              ? '系统默认输出设备'
              : c.devices
                        .where((d) => d['id'] == c.deviceId)
                        .map((d) => d['name'])
                        .firstOrNull ??
                    '所选输出设备',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: muted),
        ),
        const SizedBox(height: 15),
        Row(
          children: [
            const Text('再次识别间隔', style: TextStyle(color: muted, fontSize: 11)),
            const Spacer(),
            Text('${c.interval} 秒', style: const TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('识曲引擎', style: TextStyle(color: muted, fontSize: 11)),
            const Spacer(),
            Text(
              _engineSummary(short: true),
              style: const TextStyle(fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('洛雪插件', style: TextStyle(color: muted, fontSize: 11)),
            const Spacer(),
            Text(
              (c.lxPath.isNotEmpty || c.lxStatus.isAvailable) ? '已就绪' : '未配置',
              style: TextStyle(
                fontSize: 12,
                color: (c.lxPath.isNotEmpty || c.lxStatus.isAvailable)
                    ? accent
                    : muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text('本地记录', style: TextStyle(color: muted, fontSize: 11)),
            const Spacer(),
            Text('${c.history.length} 条', style: const TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: showLogs,
          child: const Text('查看运行记录', style: TextStyle(fontSize: 11)),
        ),
      ],
    ),
    soft: true,
  );

  Widget _errorBanner({required bool compact}) => panel(
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline_rounded, size: 17, color: accent),
        const SizedBox(width: 9),
        Expanded(
          child: SelectableText(
            c.lastError!,
            style: const TextStyle(color: accent, fontSize: 11, height: 1.5),
          ),
        ),
      ],
    ),
    soft: true,
    padding: compact ? const EdgeInsets.all(12) : null,
  );

  Widget _recentHistoryCard({required bool compact}) => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        heading(
          '最近听到',
          trailing: TextButton(
            onPressed: () => setState(() => page = 1),
            child: const Text('全部记录', style: TextStyle(fontSize: 11)),
          ),
        ),
        SizedBox(height: compact ? 4 : 8),
        if (c.history.isEmpty)
          Padding(
            padding: EdgeInsets.symmetric(vertical: compact ? 6 : 12),
            child: const Text(
              '识别成功的歌曲会留在这里。',
              style: TextStyle(color: muted, fontSize: 12),
            ),
          )
        else
          ...c.history.take(2).map((entry) => historyRow(entry, compact: true)),
      ],
    ),
    padding: compact ? const EdgeInsets.all(12) : null,
  );

  Widget dashboard({required bool compact}) {
    if (Platform.isWindows && !compact) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          desktopControlCard(),
          if (c.lastError != null) ...[
            const SizedBox(height: 12),
            _errorBanner(compact: false),
          ],
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final main = resultPanel(compact: false);
              final side = quickPanel();
              return constraints.maxWidth >= 840
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: main),
                        const SizedBox(width: 16),
                        SizedBox(width: 244, child: side),
                      ],
                    )
                  : Column(children: [main, const SizedBox(height: 14), side]);
            },
          ),
          const SizedBox(height: 18),
          _recentHistoryCard(compact: false),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        topControlCard(compact: compact),
        if (c.lastError != null) ...[
          SizedBox(height: compact ? 8 : 12),
          _errorBanner(compact: compact),
        ],
        SizedBox(height: compact ? 10 : 18),
        resultPanel(compact: compact),
        SizedBox(height: compact ? 10 : 18),
        _recentHistoryCard(compact: compact),
      ],
    );
  }

  String engineTitle(String engine) => switch (engine) {
    'netease' => '网易云音乐',
    'kugou' => '酷狗音乐',
    'shazam' => 'Shazam',
    _ => engine,
  };

  Widget _lxPlayButton(Song song, {required bool compact}) => FilledButton.icon(
    onPressed: () => playInLxMusic(song),
    style: FilledButton.styleFrom(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 9 : 11,
        vertical: compact ? 6 : 8,
      ),
      minimumSize: Size.zero,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    icon: Icon(Icons.play_arrow_rounded, size: compact ? 14 : 15),
    label: const Text('洛雪播放', style: TextStyle(fontSize: 11)),
  );

  Widget _musicJumpChip(
    Song song,
    MusicPlatform platform, {
    required bool compact,
  }) => InkWell(
    onTap: () => openMusicPlatform(song, platform),
    borderRadius: BorderRadius.circular(6),
    child: Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 7,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: c.acrylic ? 0.72 : 0.92),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color(platform.accentColorValue),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            platform.shortName,
            style: TextStyle(
              fontSize: compact ? 9.5 : 10,
              color: ink,
              fontWeight: FontWeight.w500,
              height: 1.15,
            ),
          ),
        ],
      ),
    ),
  );

  Widget _musicJumpStrip(Song song, {required bool compact}) {
    final platforms = c.visiblePlatforms;
    if (platforms.isEmpty) return const SizedBox.shrink();
    if (compact) {
      return Padding(
        padding: const EdgeInsets.only(top: 6),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < platforms.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                _musicJumpChip(song, platforms[i], compact: true),
              ],
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final platform in platforms)
            _musicJumpChip(song, platform, compact: false),
        ],
      ),
    );
  }

  Widget _musicJumpMenuButton(Song song) {
    final platforms = c.visiblePlatforms;
    if (platforms.isEmpty) return const SizedBox.shrink();
    return PopupMenuButton<MusicPlatform>(
      tooltip: '跳转至其他音乐平台',
      icon: const Icon(Icons.launch_rounded, size: 16, color: muted),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 30, height: 30),
      onSelected: (platform) => openMusicPlatform(song, platform),
      itemBuilder: (context) => [
        for (final platform in platforms)
          PopupMenuItem(
            value: platform,
            height: 36,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(platform.accentColorValue),
                  ),
                ),
                const SizedBox(width: 8),
                Text(platform.name, style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
      ],
    );
  }

  Widget engineColumn(String engine, IconData icon, {required bool compact}) {
    final songs = c.candidates.where((s) => s.engine == engine).toList();
    final enabled = c.engine == 'parallel' || c.engine == engine;
    final note = c.engineNotes[engine];
    final badgeText = !enabled
        ? '未启用'
        : songs.isNotEmpty
        ? '${songs.length} 个候选'
        : note != null
        ? '无匹配'
        : '待识别';
    final badgeColor = songs.isNotEmpty ? accent : muted;
    final top = songs.isEmpty ? null : songs.first;

    return Container(
      padding: compact
          ? const EdgeInsets.symmetric(horizontal: 11, vertical: 9)
          : const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: canvas.withValues(alpha: c.acrylic ? 0.56 : 0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: compact ? 14 : 16, color: badgeColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  engineTitle(engine),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: compact ? 12.5 : 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 6 : 7,
                  vertical: compact ? 2 : 3,
                ),
                decoration: BoxDecoration(
                  color: songs.isNotEmpty
                      ? const Color(0xFFF7E8D7)
                      : Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    color: badgeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          Divider(height: compact ? 10 : 18, color: line),
          if (!enabled)
            Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 4 : 14),
              child: Text(
                '当前仅启用${engineTitle(c.engine)}',
                style: const TextStyle(color: muted, fontSize: 12),
              ),
            )
          else if (top == null)
            Padding(
              padding: EdgeInsets.symmetric(vertical: compact ? 4 : 14),
              child: Text(
                note ?? '等待识别音乐…',
                style: const TextStyle(
                  color: muted,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            )
          else if (compact) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        top.title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.25,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        top.album.isNotEmpty
                            ? '${top.artist.isEmpty ? '未知歌手' : top.artist} · ${top.album}'
                            : (top.artist.isEmpty ? '未知歌手' : top.artist),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: muted, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _lxPlayButton(top, compact: true),
                    const SizedBox(width: 2),
                    _compactIconAction(
                      tooltip: '复制歌名和歌手',
                      icon: Icons.copy_rounded,
                      size: 15,
                      onPressed: () => copySong(top),
                    ),
                    if (top.url.isNotEmpty)
                      _compactIconAction(
                        tooltip: '在浏览器查看',
                        icon: Icons.open_in_new_rounded,
                        size: 15,
                        onPressed: () => openSong(top),
                      ),
                  ],
                ),
              ],
            ),
            _musicJumpStrip(top, compact: true),
          ] else ...[
            SelectableText(
              top.title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              top.artist.isEmpty ? '未知歌手' : top.artist,
              style: const TextStyle(color: muted, fontSize: 12),
            ),
            if (top.album.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                top.album,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 11),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 4,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _lxPlayButton(top, compact: false),
                IconButton(
                  tooltip: '复制歌名和歌手',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => copySong(top),
                  icon: const Icon(Icons.copy_rounded, size: 15, color: muted),
                ),
                if (top.url.isNotEmpty)
                  IconButton(
                    tooltip: '在浏览器查看',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => openSong(top),
                    icon: const Icon(
                      Icons.open_in_new_rounded,
                      size: 15,
                      color: muted,
                    ),
                  ),
              ],
            ),
            _musicJumpStrip(top, compact: false),
          ],
          if (songs.length > 1) ...[
            Divider(height: compact ? 10 : 18, color: line),
            ...songs
                .skip(1)
                .take(compact ? 1 : 2)
                .map(
                  (extra) => Padding(
                    padding: EdgeInsets.only(bottom: compact ? 2 : 6),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                extra.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              Text(
                                extra.artist,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: muted,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: '在洛雪播放',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => playInLxMusic(extra),
                          icon: const Icon(
                            Icons.play_circle_outline_rounded,
                            size: 16,
                            color: accent,
                          ),
                        ),
                        IconButton(
                          tooltip: '复制',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => copySong(extra),
                          icon: const Icon(
                            Icons.copy_rounded,
                            size: 14,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            if (songs.length > (compact ? 2 : 3))
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => showCandidates(songs),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: Text(
                    '查看全部 ${songs.length} 个候选',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget resultPanel({required bool compact}) {
    const specs = [
      ('netease', Icons.album_rounded),
      ('kugou', Icons.graphic_eq_rounded),
      ('shazam', Icons.waves_rounded),
    ];
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (compact)
            Row(
              children: [
                const Text(
                  '这段旋律',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  c.lastRecognized == null
                      ? _engineSummary(short: true)
                      : clock(c.lastRecognized!),
                  style: const TextStyle(color: muted, fontSize: 10),
                ),
              ],
            )
          else
            heading(
              '这段旋律',
              subtitle: c.hasLatest
                  ? '三个识曲源并排展示，任选一首即可直接跳转洛雪播放。'
                  : '听到喜欢的，就留下来 · 播放一段音乐或导入音频开始三源并行识曲。',
              trailing: c.lastRecognized == null
                  ? null
                  : Text(
                      clock(c.lastRecognized!),
                      style: const TextStyle(color: muted, fontSize: 10),
                    ),
            ),
          SizedBox(height: compact ? 10 : 16),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth >= 700) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < specs.length; i++) ...[
                      if (i > 0) const SizedBox(width: 12),
                      Expanded(
                        child: engineColumn(
                          specs[i].$1,
                          specs[i].$2,
                          compact: false,
                        ),
                      ),
                    ],
                  ],
                );
              }
              return Column(
                children: [
                  for (int i = 0; i < specs.length; i++) ...[
                    if (i > 0) SizedBox(height: compact ? 8 : 12),
                    engineColumn(specs[i].$1, specs[i].$2, compact: compact),
                  ],
                ],
              );
            },
          ),
        ],
      ),
      padding: compact ? const EdgeInsets.all(12) : null,
    );
  }

  Widget historyPage() {
    final rows = c.history
        .where(
          (h) => '${h.song.title} ${h.song.artist}'.toLowerCase().contains(
            search.toLowerCase(),
          ),
        )
        .toList();
    return panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(
            '识曲历史',
            subtitle: '跟随软件文件夹保存，最多保留 500 条。',
            trailing: TextButton.icon(
              onPressed: c.history.isEmpty ? null : confirmClear,
              icon: const Icon(Icons.delete_outline_rounded, size: 17),
              label: const Text('清空', style: TextStyle(fontSize: 12)),
            ),
          ),
          const SizedBox(height: 17),
          TextField(
            onChanged: (s) => setState(() => search = s),
            decoration: const InputDecoration(
              hintText: '搜索歌名或歌手',
              prefixIcon: Icon(Icons.search_rounded, size: 19),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 38),
              child: Center(
                child: Text(
                  search.isEmpty ? '还没有识曲记录' : '没有找到匹配的记录',
                  style: const TextStyle(color: muted, fontSize: 13),
                ),
              ),
            )
          else
            ...rows.map((h) => historyRow(h)),
        ],
      ),
    );
  }

  Widget historyRow(HeardSong entry, {bool compact = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      children: [
        const Icon(Icons.music_note_rounded, color: accent, size: 19),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                entry.song.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${entry.song.artist} · ${entry.song.engineName}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 10),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          '${entry.lastHeard.month}/${entry.lastHeard.day} ${clock(entry.lastHeard)}${entry.count > 1 ? ' · ${entry.count}次' : ''}',
          style: const TextStyle(color: muted, fontSize: 10),
        ),
        IconButton(
          tooltip: '在洛雪播放',
          visualDensity: VisualDensity.compact,
          onPressed: () => playInLxMusic(entry.song),
          icon: const Icon(
            Icons.play_circle_outline_rounded,
            size: 18,
            color: accent,
          ),
        ),
        if (!compact) ...[
          _musicJumpMenuButton(entry.song),
          IconButton(
            tooltip: '复制',
            visualDensity: VisualDensity.compact,
            onPressed: () => copySong(entry.song),
            icon: const Icon(Icons.copy_rounded, size: 16, color: muted),
          ),
          IconButton(
            tooltip: '打开',
            visualDensity: VisualDensity.compact,
            onPressed: () => openSong(entry.song),
            icon: const Icon(Icons.open_in_new_rounded, size: 16, color: muted),
          ),
        ],
      ],
    ),
  );

  Widget settingsPage() => Column(
    children: [
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading('识曲方式'),
            const SizedBox(height: 20),
            settingRow(
              '识曲引擎',
              '默认同时发起识别，保留各自的候选结果。',
              DropdownButton<String>(
                value: c.engine,
                underline: const SizedBox(),
                items: const [
                  DropdownMenuItem(value: 'parallel', child: Text('三引擎并行')),
                  DropdownMenuItem(value: 'netease', child: Text('仅网易云音乐')),
                  DropdownMenuItem(value: 'kugou', child: Text('仅酷狗音乐')),
                  DropdownMenuItem(value: 'shazam', child: Text('仅 Shazam')),
                ],
                onChanged: c.busy
                    ? null
                    : (v) {
                        if (v != null) c.setEngine(v);
                      },
              ),
            ),
            const Divider(height: 30, color: line),
            settingRow(
              '再次识别间隔',
              '上次识别返回结果后，等待多久再次发起识别（单位：秒，默认 0 表示立即继续，可设 0~3600 秒；请求异常时自动延长）。',
              SizedBox(
                width: 100,
                child: TextField(
                  controller: _intervalController,
                  focusNode: _intervalFocus,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    suffixText: '秒',
                    suffixStyle: const TextStyle(fontSize: 12, color: muted),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: line),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: line),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: const BorderSide(color: accent, width: 1.5),
                    ),
                  ),
                  onSubmitted: (_) => _commitInterval(),
                ),
              ),
            ),
            const Divider(height: 30, color: line),
            Text(
              Platform.isWindows ? '输出设备' : '采集音源',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              Platform.isWindows
                  ? '切换耳机或扬声器前，请先暂停识曲。'
                  : 'Android 10+ 支持系统媒体内录（需弹窗授权），或切换为麦克风收音；切换前请先暂停识曲。',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(c.deviceId),
                    initialValue: c.deviceId,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text(
                          Platform.isWindows ? '系统默认输出设备' : '默认采集音源',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      ...c.devices.map(
                        (d) => DropdownMenuItem(
                          value: d['id'],
                          child: Text(
                            d['name']!,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                      ),
                    ],
                    onChanged: c.listening
                        ? null
                        : (v) {
                            if (v != null) c.setDevice(v);
                          },
                  ),
                ),
                IconButton(
                  tooltip: '刷新设备',
                  onPressed: c.listening ? null : c.refreshDevices,
                  icon: const Icon(
                    Icons.refresh_rounded,
                    size: 18,
                    color: muted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(
              '洛雪播放器插件',
              subtitle: '为识别到的歌曲提供一键跳转洛雪音乐播放或搜索能力。',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.lxPath.isNotEmpty || c.lxStatus.isAvailable
                          ? const Color(0xFFF7E8D7)
                          : canvas,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      c.lxPath.isNotEmpty
                          ? '已指定程序'
                          : c.lxStatus.schemeRegistered
                          ? '已检测到协议'
                          : c.lxStatus.detectedPath.isNotEmpty
                          ? '已检测到安装路径'
                          : '未检测到洛雪',
                      style: TextStyle(
                        fontSize: 10,
                        color: c.lxPath.isNotEmpty || c.lxStatus.isAvailable
                            ? accent
                            : muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '刷新检测',
                    onPressed: c.refreshLxStatus,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      size: 17,
                      color: muted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            settingRow(
              '默认跳转动作',
              '点击结果卡片上的“洛雪播放”按钮时执行的指令。',
              DropdownButton<String>(
                value: c.lxAction,
                underline: const SizedBox(),
                items: LxMusicPlugin.supportedActions
                    .map(
                      (a) => DropdownMenuItem(
                        value: a,
                        child: Text(LxMusicPlugin.actionLabel(a)),
                      ),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) c.setLxAction(v);
                },
              ),
            ),
            if (Platform.isWindows) ...[
              const Divider(height: 28, color: line),
              const Text(
                '洛雪程序路径（可选）',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 7),
              Text(
                c.lxPath.isNotEmpty
                    ? '当前使用自定义路径：${c.lxPath}'
                    : c.lxStatus.schemeRegistered
                    ? '默认通过系统 lxmusic:// 协议唤醒洛雪桌面版。'
                    : c.lxStatus.detectedPath.isNotEmpty
                    ? '自动回退至已检测程序：${c.lxStatus.detectedPath}'
                    : '未检测到系统协议，若使用绿色版请选择 lx-music-desktop.exe。',
                style: const TextStyle(color: muted, fontSize: 11, height: 1.6),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: c.chooseLxExecutable,
                    icon: const Icon(Icons.folder_open_rounded, size: 16),
                    label: const Text('选择程序', style: TextStyle(fontSize: 12)),
                  ),
                  if (c.lxPath.isNotEmpty)
                    TextButton(
                      onPressed: () => c.setLxPath(''),
                      child: const Text('恢复默认协议', style: TextStyle(fontSize: 12)),
                    ),
                  TextButton.icon(
                    onPressed: () => playInLxMusic(
                      const Song(
                        title: '晴天',
                        artist: '周杰伦',
                        engine: 'netease',
                        trackId: '',
                      ),
                      action: 'search',
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text('测试唤醒洛雪', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ] else ...[
              const Divider(height: 24, color: line),
              Text(
                c.lxStatus.schemeRegistered
                    ? '已检测到洛雪音乐安卓版，可直接通过 lxmusic:// 协议跳转播放。'
                    : '未检测到洛雪音乐安卓版，请确认已安装 v1.6.0 及以上版本。',
                style: const TextStyle(color: muted, fontSize: 11, height: 1.6),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading(
              '多平台音乐跳转',
              subtitle: '优先通过客户端协议唤醒对应应用；未安装或唤醒失败时自动打开网页搜索。',
              trailing: TextButton(
                onPressed: c.resetMusicLinkOrder,
                child: const Text('恢复默认', style: TextStyle(fontSize: 11)),
              ),
            ),
            const SizedBox(height: 10),
            for (int i = 0; i < c.musicLinkOrder.length; i++) ...[
              if (i > 0) const Divider(height: 14, color: line),
              Row(
                children: [
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Color(c.musicLinkOrder[i].accentColorValue),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      c.musicLinkOrder[i].name,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '上移',
                    visualDensity: VisualDensity.compact,
                    onPressed: i == 0
                        ? null
                        : () => c.moveMusicLink(c.musicLinkOrder[i], -1),
                    icon: const Icon(Icons.arrow_upward_rounded, size: 16),
                  ),
                  IconButton(
                    tooltip: '下移',
                    visualDensity: VisualDensity.compact,
                    onPressed: i == c.musicLinkOrder.length - 1
                        ? null
                        : () => c.moveMusicLink(c.musicLinkOrder[i], 1),
                    icon: const Icon(Icons.arrow_downward_rounded, size: 16),
                  ),
                  const SizedBox(width: 4),
                  Switch(
                    value: c.musicLinkEnabled.contains(c.musicLinkOrder[i]),
                    onChanged: (v) =>
                        c.setMusicLinkEnabled(c.musicLinkOrder[i], v),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 16),
      panel(
        Column(
          children: [
            heading('外观与通知'),
            const SizedBox(height: 16),
            if (Platform.isWindows) ...[
              settingRow(
                '亚克力模糊',
                '暖色半透明背景；关闭后使用纯色背景。',
                Switch(value: c.acrylic, onChanged: c.setAcrylic),
              ),
              const Divider(height: 25, color: line),
              settingRow(
                '托盘悬浮状态窗',
                '最小化或隐藏至系统托盘时显示置顶半透明小窗；左键启停识曲，拖拽移动位置，右键打开菜单。',
                Switch(
                  value: c.floatingEnabled,
                  onChanged: c.setFloatingEnabled,
                ),
              ),
              const Divider(height: 25, color: line),
            ],
            settingRow(
              '识别结果通知',
              Platform.isWindows
                  ? '发现新歌曲时显示 Windows 托盘通知。'
                  : '发现新歌曲时显示系统通知。',
              Switch(value: c.notifications, onChanged: c.setNotifications),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      panel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            heading('数据与隐私'),
            const SizedBox(height: 15),
            Text(
              Platform.isWindows
                  ? '记录与设置保存在程序同级的数据库中，移动软件文件夹即可一起带走。音频仅保留最近 12 秒内存缓存，不保存录音文件。'
                  : '记录与设置保存在应用本地私有数据库中。音频仅保留最近 6 秒内存缓存，不保存录音文件。',
              style: const TextStyle(color: muted, fontSize: 12, height: 1.8),
            ),
            const SizedBox(height: 9),
            const Text(
              '识曲时向网易云与 Shazam 发送本地计算的音频指纹，向酷狗发送短音频片段。各家曲库与返回版本可能不同。',
              style: TextStyle(color: muted, fontSize: 12, height: 1.8),
            ),
            const SizedBox(height: 13),
            SelectableText(
              '${c.store.directory}${Platform.pathSeparator}lysia.sqlite',
              style: const TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 10),
            const Text(
              '导入格式：WAV、MP3、FLAC、OGG Vorbis、AAC、M4A、WMA。',
              style: TextStyle(color: muted, fontSize: 11),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: showLogs,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text('查看运行记录', style: TextStyle(fontSize: 11)),
            ),
          ],
        ),
      ),
    ],
  );
  Widget settingRow(String title, String subtitle, Widget control) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 7),
            Text(
              subtitle,
              style: const TextStyle(color: muted, fontSize: 11, height: 1.7),
            ),
          ],
        ),
      ),
      const SizedBox(width: 18),
      control,
    ],
  );
  Future<void> copySong(Song song) async {
    await Clipboard.setData(
      ClipboardData(text: '${song.title} - ${song.artist}'),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('已复制歌名和歌手'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> openSong(Song song) async {
    try {
      await NativeAudio.channel.invokeMethod('openUrl', song.url);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(friendlyError(e))));
      }
    }
  }

  Future<void> openMusicPlatform(Song song, MusicPlatform platform) async {
    try {
      final result = await c.openInMusicPlatform(song, platform);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.usedScheme
                  ? '已在${platform.name}中打开：${song.title}'
                  : '未检测到${platform.name}客户端，已打开网页搜索',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyError(e))),
        );
      }
    }
  }

  Future<void> playInLxMusic(Song song, {String? action}) async {
    try {
      await c.playInLxMusic(song, action: action);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已发送至洛雪音乐：${song.title}'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final message = e is PlatformException
            ? (e.message ?? friendlyError(e))
            : friendlyError(e);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            action: SnackBarAction(
              label: '去设置',
              onPressed: () => setState(() => page = 2),
            ),
          ),
        );
      }
    }
  }

  void showCandidates(List<Song> songs) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('${songs.first.engineName} · 候选结果'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: songs
                .map(
                  (s) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(s.title, style: const TextStyle(fontSize: 13)),
                    subtitle: Text(
                      '${s.artist}${s.album.isNotEmpty ? '\n${s.album}' : ''}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    isThreeLine: s.album.isNotEmpty,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: '在洛雪播放',
                          onPressed: () => playInLxMusic(s),
                          icon: const Icon(
                            Icons.play_circle_outline_rounded,
                            size: 18,
                            color: accent,
                          ),
                        ),
                        _musicJumpMenuButton(s),
                        IconButton(
                          tooltip: '复制',
                          onPressed: () => copySong(s),
                          icon: const Icon(Icons.copy_rounded, size: 17),
                        ),
                        if (s.url.isNotEmpty)
                          IconButton(
                            tooltip: '在浏览器查看',
                            onPressed: () => openSong(s),
                            icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('关闭'),
        ),
      ],
    ),
  );
  void showLogs() => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('运行记录'),
      content: SizedBox(
        width: 640,
        height: 320,
        child: SingleChildScrollView(
          child: SelectableText(
            c.logs.isEmpty ? '暂无记录。' : c.logs.join('\n\n'),
            style: const TextStyle(fontSize: 11, height: 1.8),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('关闭'),
        ),
      ],
    ),
  );
  Future<void> confirmClear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空识曲历史？'),
        content: const Text('将删除本软件保存的所有识曲记录。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (confirmed == true) c.clearHistory();
  }

  String clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class WavePainter extends CustomPainter {
  WavePainter(this.level, this.active);
  final double level;
  final bool active;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 18; i++) {
      final shape = .25 + .75 * math.sin(i * 1.7).abs();
      final height =
          4 +
          size.height *
              shape *
              (active ? (.1 + math.min(level * 9, .85)) : .08);
      p.color = active ? accent.withValues(alpha: .3 + shape * .6) : line;
      final x = 3 + i * (size.width - 6) / 17;
      canvas.drawLine(
        Offset(x, (size.height - height) / 2),
        Offset(x, (size.height + height) / 2),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(WavePainter old) =>
      old.level != level || old.active != active;
}
