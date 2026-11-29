# 更新记录

## v0.3.0

- **新增 Android 端完整支持**：基于 `MediaProjection`（`AudioPlaybackCapture`）实现 Android 10+ 系统媒体内录（默认拉起应用/屏幕共享授权窗），兼容麦克风采集，并以原生 `MediaCodec`/`MediaExtractor` 支持本地音频文件导入识别。
- **新增 Shazam 洁净室识别引擎**：纯 Dart 实现 Shazam 声学指纹（依据 MIT 许可的 `shazamio-core` v2.1.0 协议规范洁净室编写，含 `8 kHz -> 16 kHz` 重采样、RFFT、频带峰值提取与 CRC32 签名序列化，不含任何 GPL-3.0 衍生代码）；公开包无需额外组件即可直接并发使用酷狗与 Shazam。
- **接入洛雪音乐播放器插件**：桌面版与安卓版结果卡片新增一键 `洛雪播放`（支持播放/搜索Play/稍后播/搜索动作），支持自动检测 `lxmusic://` 协议或指定程序路径。
- **全新融合紧凑首页**：将自动识曲与聆听设置融合为紧凑两行卡片——操作行直显实时监听秒数与弱信号提示，底部暖色单行状态条集成音源（移动端简化显示为 `系统内录`）、间隔、引擎与洛雪就绪状态，直达设置并显著释放下方三引擎结果可视区域。
- **图标与许可规范升级**：制作无边缘杂色的跨端统一图标（同步 Android 自适应图标与 Windows ICO）；完善 `THIRD_PARTY.md` 中对 Shazam（MIT）、酷狗/洛雪（Apache-2.0）、网易云接口（MIT，AFP 二进制继续排除）与原创 PolyForm Noncommercial 1.0.0 的逐项协议梳理。

### 公开包说明

`v0.3.0` 公开源码、Windows x64 压缩包与 Android APK 均通过 `-PublicRelease` 构建，不含未核验分发授权的网易云 `afp.js` 与 `afp.wasm.js`。公开包**开箱即可使用酷狗音乐与 Shazam 双平台识别**；如需启用网易云识别，可自行准备有权使用且可信的 `afp.js` 与 `afp.wasm.js` 放入对应目录的 `plugins/netease/` 后重启（校验值见 [assets/afp/README.md](assets/afp/README.md)）。

## v0.2.0

- 软件正式命名为“聆汐 · Lysia”。
- 默认并行请求网易云与酷狗，保留双平台候选，支持单侧失败后的结果保留。
- 增加 MP3、FLAC、OGG Vorbis、AAC、M4A、WMA 导入，保留 WAV 与系统声音内录。
- 历史和设置存放在 EXE 同级，支持旧版默认目录数据复制迁移。
- 橙白、暖黄配色，收紧首页布局，增加可关闭的亚克力效果。
- 原创代码采用 PolyForm Noncommercial 1.0.0；新增 AGENTS.md 开发交接。

### 公开包说明

此版本为 Windows x64 预览版。公开包可直接使用酷狗识别。网易云 AFP 第三方组件的分发授权尚未确认，因此公开源码和二进制均不包含这两个文件。用户须自行提供有权使用且可信的 `afp.js`、`afp.wasm.js`，放到 EXE 同级 `plugins/netease/` 后重启，即可使用网易云；来源核对信息见 assets/afp/README.md。

OGG 仅支持 Vorbis。其他编码依赖系统媒体组件。识别依赖网络、平台接口及曲库。Android 与洛雪集成尚未实现。
