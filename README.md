# 聆汐 · Lysia

跨平台（Windows x64 / Android 10+）系统音乐识别工具：Flutter + Dart 界面与识别调度，Windows C++ WASAPI 系统内录，Android `MediaProjection`（`AudioPlaybackCapture`）系统内录与麦克风采集。

> **公开源码与下载包声明：** 公开源码及 `-PublicRelease` 发布包不包含分发许可尚未确认的网易云 AFP 第三方组件（`afp.js`、`afp.wasm.js`），因此**公开包开箱即用酷狗音乐 + Shazam 双平台并发识别**；网易云需自行准备有权使用的本地组件后放到 `plugins/netease/` 启用，见 [组件说明](assets/afp/README.md)。

## v0.3.0 更新亮点

- **跨平台支持 Windows x64 与 Android**：Windows WASAPI loopback 系统内录；Android 10+ 支持应用媒体内录（默认直接拉起共享授权窗，可单选应用或共享整个屏幕），并兼容麦克风收音。
- **三引擎并行识别（新增 Shazam）**：默认并行请求网易云、酷狗与 Shazam，首页三列（移动端纵向三卡片）同时呈现候选，各路独立容错、互不覆盖。
- **洁净室自研 Shazam 指纹引擎**：`lib/shazam.dart` 依据 MIT 许可的 `shazamio-core` v2.1.0 / `ShazamIO` 协议规范洁净重写（纯 Dart FFT、峰值提取、CRC32 签名序列化），公开包无需外置组件即可离线生成 Shazam 指纹。
- **紧凑融合控制卡片**：顶部融合为两行紧凑卡片——第一行操作区（`连续识曲` / `识别一次` / `导入音频`；监听中切换为 `暂停识曲` / `已采集 x.x 秒` / `音量小，不提交识别`），第二行单行暖色状态条（音源、间隔、引擎、洛雪状态），直达设置且释放首页可视面积。
- **洛雪音乐播放器插件（桌面版 & 安卓版）**：识别结果一键 `洛雪播放`（支持 `searchPlay`、`playLater`、`search` 跳转，通过 `lxmusic://` URL Scheme 联动），自动检测安装路径/协议与自定义路径兜底。
- **双端视觉统一**：统一 Windows `.ico` 与 Android 自适应启动图标（消除边缘杂色）及橙白暖黄设计语言。

## 使用说明

### Windows x64

1. 从 [Releases](https://github.com/XingYu4m18/Lysia/releases) 下载 `Lysia-v0.3.0-Windows-x64.zip`，完整解压到有写入权限的目录（请保留全部 DLL 与 `data` 目录），运行 `lysia.exe`。
2. 播放电脑音乐后点击首页 `连续识曲` 或 `识别一次`，也可点击 `导入音频`（支持 WAV、MP3、FLAC、OGG Vorbis、AAC、M4A、WMA，至少 3 秒）。
3. 公开包默认开箱可用 **酷狗** 与 **Shazam**；未准备网易云 AFP 组件时，在三引擎并行下会各自独立返回酷狗/Shazam 结果（也可在 `设置` 中切换为单引擎或指定洛雪播放器路径）。
4. 关闭窗口后最小化至系统托盘；窗口右上角退出按钮或托盘菜单可彻底退出。

### Android

1. 从 [Releases](https://github.com/XingYu4m18/Lysia/releases) 安装 `Lysia-v0.3.0-Android-public.apk`（支持 Android 10+ 系统媒体内录；若需在洛雪音乐安卓版中播放，请同时安装洛雪音乐安卓端）。
2. 点击 `连续识曲` 或 `识别一次`，系统将弹出屏幕/媒体录制授权框（“要开始使用聆汐·Lysia录制或投放吗？”），可按需选择“单个应用（如洛雪音乐）”或“整个屏幕”。软件仅实时分析音频内存缓冲，不保存录音或画面。
3. 支持通过系统文件选择器导入音频文件（原生 `MediaCodec`/`MediaExtractor` 解码），并在结果卡片一键跳转洛雪音乐播放或搜索。

### 可选启用网易云识别

如果你有合法使用权并信任原网易云 AFP 文件，请将 `afp.js` 与 `afp.wasm.js` 放入以下目录后重启：
- **Windows**：`lysia.exe` 同级目录的 `plugins\netease\`
- **Android**：应用数据目录下的 `plugins/netease/`

外置文件会作为代码加载执行，请务必核对 [assets/afp/README.md](assets/afp/README.md) 中的校验值，切勿使用来源不明的脚本。

## 数据与隐私

- Windows 数据存放在 `lysia.exe` 同级 `lysia.sqlite`（兼容保留并只读迁移旧版 `%LOCALAPPDATA%/Tingjian/tingjian.sqlite`），运行时产生 `-wal`、`-shm` 文件，迁移前请彻底退出。
- Android 数据存放在应用私有目录 `lysia.sqlite`。
- 音频仅保存在内存环形缓冲中，识别时：酷狗接收 8 kHz 单声道短 PCM 片段，Shazam 与网易云（若启用）仅接收声学指纹；程序不写入录音文件，也不在未操作时后台采集。
- 发布压缩包与源码不包含任何用户数据库、缓存或测试音频。

## 开发与构建

验证环境：Flutter 3.50 / Dart 3.14、Visual Studio 2026 C++ 工具链（Windows SDK、NuGet CLI）、JDK 25 & Android SDK（compileSdk 36 / NDK 28.2）。

- `flutter pub get`
- `flutter analyze`
- `flutter test`
- Windows 公开版打包：`powershell -ExecutionPolicy Bypass -File tool/build_windows.ps1 -PublicRelease`
- Android 公开版打包：`powershell -ExecutionPolicy Bypass -File tool/build_android.ps1 -PublicRelease`

为规避中文路径和长路径对 Flutter Windows / Android 构建工具链的影响，构建脚本会自动将源码同步至纯英文暂存目录（如 `D:\Antigravity_ws\.build\public-app`）进行构建（同时剔除 `afp.js` / `afp.wasm.js`），产物输出至仓库同级 `outputs/` 目录。完整本地开发如需内建 AFP，见 [组件说明](assets/afp/README.md)。

## 开源与接口协议说明

- **原创代码**：采用 [PolyForm Noncommercial License 1.0.0](LICENSE)（允许非商业使用、修改和再分发，禁止商用；准确属性为“源码可用”，非 OSI 定义的开源软件）。
  `Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.`
- **接口协议与第三方依赖**：各保留原始许可，详见 [THIRD_PARTY.md](THIRD_PARTY.md)：
  - Shazam 声学指纹 (`lib/shazam.dart`)：参考 **MIT License** 的 [`shazamio-core` v2.1.0](https://github.com/shazamio/shazamio-core) / [`ShazamIO`](https://github.com/shazamio/ShazamIO) 规范洁净室编写，严格不含任何 GPL-3.0（`SongRec` / `vibra`）衍生代码。
  - 酷狗识别协议 (`lib/recognition.dart`)：参考 **Apache License 2.0** 的 [`LX-N-X-Music`](https://github.com/zhzipu/LX-N-X-Music) 请求结构实现。
  - 洛雪音乐跳转协议 (`lib/lx_music.dart`)：仅按 [`lx-music-desktop`](https://github.com/lyswhut/lx-music-desktop) / [`lx-music-mobile`](https://github.com/lyswhut/lx-music-mobile)（**Apache License 2.0**）公开的 `lxmusic://` URL Scheme 进行外部应用拉起，未包含任何洛雪源码。
  - 网易云接口包装 (`lib/recognition.dart`)：请求格式参考 **MIT License** 的 [`NeteaseCloudMusicApiEnhanced/api-enhanced`](https://github.com/NeteaseCloudMusicApiEnhanced/api-enhanced)；未核验分发的 `afp.js` / `afp.wasm.js` 保持排除。
  - 第三方解码器（`stb_vorbis.c` Public Domain / MIT）及 Flutter / Pub 依赖许可声明随包附带在 `licenses/`、`THIRD_PARTY.md` 与 `NOTICES.Z` 中。

开发交接与架构详情见 [AGENTS.md](AGENTS.md)。
