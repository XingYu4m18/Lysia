# 聆汐 · Lysia

跨平台（Windows x64 / Android 10+）系统音乐识别工具：Flutter + Dart 界面与识别调度，Windows C++ WASAPI 系统内录，Android `MediaProjection`（`AudioPlaybackCapture`）系统内录与麦克风采集。

> **单一完整版发布：** Windows 与 Android 源码与安装包均已内置网易云音乐（`assets/afp/afp.js`、`assets/afp/afp.wasm.js`）、酷狗音乐与 Shazam 三引擎，不再区分公开版与完整版。

## v0.3.5 更新亮点

- **多平台音乐快捷跳转（网易云 / QQ 音乐 / Apple Music / 酷我 / 酷狗 / 汽水音乐，不含 Spotify）**：识别成功后可一键跳转 6 大平台，优先通过客户端 URL Scheme / Deep Link 唤醒已安装应用，未检测到客户端时自动回退至网页搜索链接；设置页支持调整展示开关与排序。
- **Windows 托盘迷你悬浮状态窗**：最小化或关闭隐藏至系统托盘时展示原生 Win32/GDI+ 置顶半透明悬浮小窗（自动记忆位置、跨会话保留），清晰呈现待机 / 采集中 / 识别中 / 已命中歌曲状态；左键直接启停识曲（与拖拽区分），右键打开快捷菜单，并在设置页与托盘菜单提供启停开关。

## v0.3.4 更新亮点

- **全新安装默认“再次识别间隔”调整为 `0` 秒**：Windows 与 Android 初次安装时默认再次识别间隔由 `6` 秒改为 `0` 秒（结果返回后采到新片段即继续下一轮识曲，已有用户本地自定义配置不变）。

## v0.3.3 更新亮点

- **设置重命名为“再次识别间隔”并开放 `0` 秒起设**：明确解释“上次识别返回结果后，等待多久再次发起识别（单位：秒，0 表示立即继续，可设 0~3600 秒；请求异常时自动延长）”；全新安装默认值保持 `6` 秒。
- **采集与倒计时状态更贴合实际过程**：首次 6 秒采集期改用整秒显示（`已采集 0 / 6 秒` ～ `已采集 5 / 6 秒`）；采满提交与结果返回等待期间统一切换为 `音频采集完毕` + `正在识别` / `x秒后再次尝试识别`。

## v0.3.2 更新亮点

- **Android 采集缓冲与显示对齐 6 秒**：将 Android `AudioCaptureService` 环形缓冲调整为 6 秒，首页监听进度显示改为 `已采集 x.x / 6 秒`（与三引擎 6 秒识曲窗口一致，不再升至 `12.0 秒`）。
- **全新安装默认识别间隔改为 6 秒**：Windows 与 Android 初次安装时默认检查间隔由 `20` 秒调整为 `6` 秒（可在设置中自定义调整，已保存的本地配置不受影响）。

## v0.3.1 更新亮点

- **Windows 端方案 A 回滚与修复**：
  - 首页还原回 `v0.2.0` 的桌面状态卡片（状态点、状态标题、实时详情、音量波形、`开启自动识曲` / `识别一次` / `导入音频`、6 秒采集进度条）以及右侧 `聆听设置`（含 `查看运行记录` 弹窗按钮），同时保留三引擎并行分列结果与一键 `洛雪播放`。
  - 移除硬编码 `127.0.0.1:7890` / `10809` 代理设置，恢复标准 `HttpClient()` 默认网络行为。
- **统一内置网易云 AFP 组件**：取消 `.gitignore` 对 `assets/afp/afp.js`、`assets/afp/afp.wasm.js` 的忽略及 `-PublicRelease` 区分，源码仓库与双端安装包均直接内置三引擎完整能力。
- **跨平台核心能力（继承自 v0.3.0）**：
  - Windows WASAPI loopback 系统内录 + Android 10+ `MediaProjection` 系统内录 / 麦克风收音 + 多格式本地文件导入。
  - 洁净室自研 Shazam 指纹引擎（`lib/shazam.dart`）与洛雪音乐播放器插件联动（`lxmusic://` URL Scheme）。
  - Android 端继续保留适配手机竖屏的紧凑两行控制卡片，并支持在设置页查看运行记录。

## 使用说明

### Windows x64

1. 从 [Releases](https://github.com/XingYu4m18/Lysia/releases) 下载 `Lysia-v0.3.5-Windows-x64.zip`，完整解压到有写入权限的目录（请保留全部 DLL 与 `data` 目录），运行 `lysia.exe`。
2. 播放电脑音乐后点击首页 `开启自动识曲` 或 `识别一次`，也可点击 `导入音频`（支持 WAV、MP3、FLAC、OGG Vorbis、AAC、M4A、WMA，至少 3 秒）。
3. 开箱即用 **网易云音乐 + 酷狗音乐 + Shazam** 三引擎并行识别，也可在 `设置` 中切换为单引擎或指定洛雪播放器路径；首页右侧 `聆听设置` 支持查看运行记录。
4. 关闭窗口后最小化至系统托盘；窗口右上角退出按钮或托盘菜单可彻底退出。

### Android

1. 从 [Releases](https://github.com/XingYu4m18/Lysia/releases) 安装 `Lysia-v0.3.5-Android.apk`（支持 Android 10+ 系统媒体内录；若需在洛雪音乐安卓版中播放，请同时安装洛雪音乐安卓端）。
2. 点击 `连续识曲` 或 `识别一次`，系统将弹出屏幕/媒体录制授权框（“要开始使用聆汐·Lysia录制或投放吗？”），可按需选择“单个应用（如洛雪音乐）”或“整个屏幕”。软件仅实时分析音频内存缓冲，不保存录音或画面。
3. 支持通过系统文件选择器导入音频文件（原生 `MediaCodec`/`MediaExtractor` 解码），并在结果卡片一键跳转洛雪音乐播放或搜索。

### 可选外置网易云组件覆盖

程序默认加载内置的 `assets/afp/afp.js` 与 `assets/afp/afp.wasm.js`。如需临时替换测试版本，可将其放入以下目录后重启（优先读取外置目录）：
- **Windows**：`lysia.exe` 同级目录的 `plugins\netease\`
- **Android**：应用数据目录下的 `plugins/netease/`

## 数据与隐私

- Windows 数据存放在 `lysia.exe` 同级 `lysia.sqlite`（兼容保留并只读迁移旧版 `%LOCALAPPDATA%/Tingjian/tingjian.sqlite`），运行时产生 `-wal`、`-shm` 文件，搬迁或备份前请彻底退出。
- Android 数据存放在应用私有目录 `lysia.sqlite`。
- 音频仅保存在内存环形缓冲中，识别时：酷狗接收 8 kHz 单声道短 PCM 片段，Shazam 与网易云接收声学指纹；程序不写入录音文件，也不在未操作时后台采集。
- 发布压缩包与源码不包含任何用户数据库、缓存或测试音频。

## 开发与构建

验证环境：Flutter 3.50 / Dart 3.14（从环境变量 `PATH` 读取）、Visual Studio 2026 C++ 工具链（Windows SDK、NuGet CLI）、JDK 25 & Android SDK（compileSdk 36 / NDK 28.2）。

- `flutter pub get`
- `flutter analyze`
- `flutter test`
- Windows 打包：`powershell -ExecutionPolicy Bypass -File tool/build_windows.ps1`
- Android 打包：`powershell -ExecutionPolicy Bypass -File tool/build_android.ps1`

所有构建产物（`output/`，本地构建不生成 `.zip` 压缩包）均严格输出到项目目录内；Windows 打包在项目内 `.build\app` 通过临时 `subst` 盘符完成构建，Android 打包在检测到非 ASCII 路径时会在系统 `%TEMP%` 进行瞬时构建并在结束后清理临时目录，不在项目外遗留文件或产物。

## 开源与接口协议说明

- **原创代码**：采用 [PolyForm Noncommercial License 1.0.0](LICENSE)（允许非商业使用、修改和再分发，禁止商用；准确属性为“源码可用”，非 OSI 定义的开源软件）。
  `Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.`
- **接口协议与第三方依赖**：各保留原始许可，详见 [THIRD_PARTY.md](THIRD_PARTY.md)：
  - Shazam 声学指纹 (`lib/shazam.dart`)：参考 **MIT License** 的 [`shazamio-core` v2.1.0](https://github.com/shazamio/shazamio-core) / [`ShazamIO`](https://github.com/shazamio/ShazamIO) 规范洁净室编写，严格不含任何 GPL-3.0（`SongRec` / `vibra`）衍生代码。
  - 酷狗识别协议 (`lib/recognition.dart`)：参考 **Apache License 2.0** 的 [`LX-N-X-Music`](https://github.com/zhzipu/LX-N-X-Music) 请求结构实现。
  - 洛雪音乐跳转协议 (`lib/lx_music.dart`)：仅按 [`lx-music-desktop`](https://github.com/lyswhut/lx-music-desktop) / [`lx-music-mobile`](https://github.com/lyswhut/lx-music-mobile)（**Apache License 2.0**）公开的 `lxmusic://` URL Scheme 进行外部应用拉起，未包含任何洛雪源码。
  - 网易云接口与 AFP 组件（`lib/recognition.dart`、`assets/afp/`）：请求格式与前端 AFP 资源来自 [`NeteaseCloudMusicApiEnhanced/api-enhanced`](https://github.com/NeteaseCloudMusicApiEnhanced/api-enhanced)，详见 [assets/afp/README.md](assets/afp/README.md)。
  - 第三方解码器（`stb_vorbis.c` Public Domain / MIT）及 Flutter / Pub 依赖许可声明随包附带在 `licenses/`、`THIRD_PARTY.md` 与 `NOTICES.Z` 中。

开发交接与架构详情见 [AGENTS.md](AGENTS.md)。
