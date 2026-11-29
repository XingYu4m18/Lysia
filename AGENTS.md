# 聆汐 · Lysia 开发交接

本文件供后续开发者和编码代理接手。修改代码前先阅读 `README.md`、`THIRD_PARTY.md` 与 `assets/afp/README.md`。用户的新指令优先于这里记录的默认约定。

## 已确认的方向

- 产品名称固定为“聆汐 · Lysia”，应用版本当前为 `0.3.0+3`（`pubspec.yaml`、`lib/brand.dart` 需保持同步，Windows `Runner.rc` 与 Android `build.gradle.kts` 自动继承 `pubspec.yaml` 版本号）。
- 保持 Flutter + Dart 界面与业务逻辑，Windows 原生用 C++，Android 原生用 Kotlin。不自行重写跨平台框架。
- 已完成 Windows 桌面端、Android 移动端（Android 10+ 系统媒体内录 / 麦克风、MediaCodec 文件解码）以及洛雪音乐播放器插件集成（桌面端注册表/安装路径探测与 `lxmusic://` 唤醒；Android `Intent` 拉起与异常兜底提示）。
- 默认同时向网易云、酷狗与 Shazam 发起三引擎并行识别，首页结果区保留各家候选，单引擎失败、超时或缺少组件不得抹掉另两家的成功结果；设置页保留 `三引擎并行` 与单平台选项。
- 界面以橙白、暖黄为主；首页顶部采用**双行融合控制卡片**：第一行动作按钮（空闲：`连续识曲` / `识别一次` / `导入音频`；监听中：`暂停识曲` / `已采集 x.x 秒` / 弱信号提示 `音量小，不提交识别`），第二行单行暖色信息条（音源简名如 `系统内录` / `系统默认输出`、检查间隔、引擎摘要、洛雪就绪状态，已移除旧版运行记录条与重复设置按钮，点击直接跳转设置页）。桌面与 Android 共用一套基于 `Windows` 原图抠底的自适应图标（`tool/make_icon.py`）。
- 历史、设置位于 Windows EXE 同级或 Android 应用私有目录 `lysia.sqlite`，保持本地便携。不得擅自改为云存储或破坏旧库兼容。

## 结构与数据流

- `lib/main.dart`：初始化、便携存储、桌面窗口与 `--verify-dir` / `--verify-output` / `--verify-file` 测试入口。
- `lib/brand.dart`：品牌名（`聆汐 · Lysia`）与版本号常量 `appVersion = '0.3.0'`。
- `lib/controller.dart`：采集状态、定时识别、静音过滤、结果与历史；通过会话编号丢弃暂停后的过期结果，支持 Android 与 Windows 双端内录切换与权限恢复。
- `lib/recognition.dart`：HTTP 请求、三引擎并行调度、取消与响应解析。并行启动后再统一等待，不能改回顺序回退。
- `lib/shazam.dart`：**洁净室纯 Dart 实现**的 Shazam 声学指纹特征提取与签名序列化（基于 **MIT 许可**的 `shazamio-core` v2.1.0 / `ShazamIO` 规范：Hann 窗、2048 点 RFFT、时频局部极大值扩散筛选、4 个频段峰值编码、`0xcafe2580` 头部与 CRC32 校验生成 `data:audio/vnd.shazam.sig;base64,...`，含 8kHz -> 16kHz 线性重采样及 `Random.secure()` UUIDv4）。**严禁引入 `marin-m/SongRec` 或 `BayernMuller/vibra` 等 GPL-3.0 衍生代码。**
- `lib/lx_music.dart`：洛雪播放器插件模块，依据 **Apache-2.0** 的 `lx-music-desktop` / `lx-music-mobile` URL Scheme 规范生成 `lxmusic://music/searchPlay`、`playLater`、`search` 链接，调用原生检测与跳转。
- `lib/fingerprint.dart`：通过 `flutter_inappwebview`（Android 已升级至 `^6.2.0-beta.3` 兼容 AGP 9）在无头 WebView 中运行 `afp.js` / `afp.wasm.js` 计算网易云指纹。优先加载外部 `plugins/netease/`（Windows 为 EXE 同级，Android 为应用 `dataDirectory`），找不到时回退资产，公开包无内置资产时友好提示“酷狗与 Shazam 仍可识别”。
- `lib/audio.dart`、`lib/storage.dart`、`lib/home_page.dart`、`lib/palette.dart`、`lib/effects.dart`：原生音频桥接、SQLite 持久化（500 条上限合并连续命中）、UI 与亚克力控制。
- `windows/runner/*`：WASAPI loopback 内录（`audio_capture.*`）、Media Foundation + `stb_vorbis.c` 解码（`audio_decode.*`、`vorbis_decode.cpp`）、平台通道/托盘/文件选择/洛雪检测（`flutter_window.*`）。
- `android/app/src/main/kotlin/io/lysia/tingjian/*`：
  - `MainActivity.kt`：MethodChannel 路由、`MediaProjectionConfig.createConfigForDefaultDisplay()` 与麦克风权限请求、Intent 跳转洛雪、SAF/文件路径解析；
  - `AudioCaptureService.kt`：Android 10+ `MediaProjection` + `AudioPlaybackCaptureConfiguration` 系统媒体内录及 `MediaProjection.Callback` 生命周期管理；
  - `AudioDecoder.kt`：`MediaExtractor` + `MediaCodec` PCM 解码与重采样为 8 kHz 单声道 16-bit LE PCM。

## 开发与构建

已验证工具链：Flutter 3.50 / Dart 3.14、Visual Studio 2026 C++ 桌面工具、Windows SDK、NuGet CLI、JDK 25（Temurin）、Android SDK（`platforms;android-36`、`build-tools;36.0.0`、`ndk;28.2.13676358`）。

1. 如需内建网易云组件进行本机完整版构建，先按 `assets/afp/README.md` 准备本地 `afp.js` 与 `afp.wasm.js`；公开仓库与 `-PublicRelease` 严禁包含这两个文件。
2. `flutter pub get`
3. `flutter analyze`
4. `flutter test`
5. Windows 公开包：`powershell -ExecutionPolicy Bypass -File tool/build_windows.ps1 -PublicRelease`
6. Android 公开包：`powershell -ExecutionPolicy Bypass -File tool/build_android.ps1 -PublicRelease`

两个构建脚本都会将源码同步至工作区内的纯英文暂存目录（如 `D:\Antigravity_ws\.build\app` 或 `D:\Antigravity_ws\.build\public-app`），规避中文路径和长路径构建异常；Windows 公开产物输出到 `..\outputs\Lysia-v0.3.0-Windows-x64-public`，Android 公开 APK 输出到 `..\outputs\Lysia-v0.3.0-Android-public.apk`（Windows 脚本并自动复制 `README.md`、`CHANGELOG.md`、`THIRD_PARTY.md`、`LICENSE`、`licenses/` 与对应的 `使用说明.txt`）。内部 Dart 包名仍保留 `tingjian`；应用对外展示与包名按发布版本配置。

## 验证方法与已验证范围

- `test/core_test.dart` 覆盖 WAV 重采样、平台空响应与解析、并行屏障/单侧失败/取消、SQLite 迁移与合并持久化、自定义检查间隔、桌面与移动端紧凑两行卡片及不溢出布局、Shazam 二进制头 (`0xcafe2580` / `0x40000000` / CRC32 / 采样数填充) 以及洛雪 `lxmusic://` URI 构造。
- `lib/shazam.dart` 洁净室重写后已直接针对 ShazamIO 公开样本 `Gloria.ogg`（8 kHz PCM -> `generateShazamSignature` -> `amp.shazam.com`）实测命中 `I Will Survive - Gloria Gaynor`（验证后临时音频样本已清理）。
- `tool/verify_windows.py` 接受 EXE、显式提供的公共 WAV 与独立报告目录（`--verify-dir`），用于自动化验证文件识别与本机播放，不得改成扫描用户目录。
- 每次修改后务必重新运行 `flutter analyze`、`flutter test` 与实际打包验证（检查 `-PublicRelease` 产物中确实不含 `afp.js` / `afp.wasm.js` 与个人 `.sqlite`），再据实报告测试结果。

## 发布、许可与隐私边界

- **原创代码许可**：**PolyForm Noncommercial License 1.0.0**（非商业使用、修改与再分发，禁止商用；准确称为“源码可用”而非 OSI 开源）。分发必须保留 `LICENSE` 与声明 `Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.`。
- **第三方与接口协议**：严守 GPL 兼容性边界。`lib/shazam.dart` 已通过依据 MIT 许可的 `shazamio-core` v2.1.0 洁净室重写消除 GPL-3.0 风险；酷狗协议参考 Apache-2.0 的 `LX-N-X-Music`；洛雪插件遵循 Apache-2.0 的 `lxmusic://` Scheme；网易云请求结构参考 MIT 的 `api-enhanced`，但其编译产物 `afp.js` / `afp.wasm.js` 因原仓不可用而始终排除在公开源码及二进制之外。详见 `THIRD_PARTY.md`。
- **仓库清洁度**：不提交 `build/`、`.dart_tool/`、`android/.gradle/`、`android/local.properties`、`outputs/`、`.build/`、`.sqlite*`、`afp.js`、`afp.wasm.js`、测试音频或任何私钥/凭据。
- **隐私约束**：采集均由用户手动触发；酷狗接收短 PCM 片段，Shazam 与网易云（外置启用时）接收声学指纹；接口均为客户端公开或逆向协议，不保证长期可用，也不附带平台授权。
