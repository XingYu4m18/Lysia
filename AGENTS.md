# 聆汐 · Lysia 开发交接

本文件供后续开发者和编码代理接手。修改代码前先阅读 `README.md`、`THIRD_PARTY.md` 与 `assets/afp/README.md`。用户的新指令优先于这里记录的默认约定。

## 已确认的方向

- 产品名称固定为“聆汐 · Lysia”，应用版本当前为 `0.3.4+7`（`pubspec.yaml`、`lib/brand.dart` 需保持同步，Windows `Runner.rc` 与 Android `build.gradle.kts` 自动继承 `pubspec.yaml` 版本号）。
- 保持 Flutter + Dart 界面与业务逻辑，Windows 原生用 C++，Android 原生用 Kotlin。不自行重写跨平台框架。
- 已完成 Windows 桌面端、Android 移动端（Android 10+ 系统媒体内录 / 麦克风、MediaCodec 文件解码）以及洛雪音乐播放器插件集成（桌面端注册表/安装路径探测与 `lxmusic://` 唤醒；Android `Intent` 拉起与异常兜底提示）。
- 默认同时向网易云、酷狗与 Shazam 发起三引擎并行识别，首页结果区保留各家候选，单引擎失败或超时不得抹掉另两家的成功结果；设置页保留 `三引擎并行` 与单平台选项。
- Windows 与 Android 均为单一完整版，仓库与构建包均直接内置 `assets/afp/afp.js` 与 `assets/afp/afp.wasm.js`，不再区分 `-PublicRelease`。
- 界面以橙白、暖黄为主：
  - **Windows 桌面端**：保持 `v0.2.0` 桌面首页样式——顶部状态卡片（状态点、状态标题、实时详情、音量波形 `WavePainter`、`开启自动识曲` / `识别一次` / `导入音频`、6 秒进度条），下方左侧三引擎并列结果卡片、右侧 `聆听设置` 软色面板（含 `查看运行记录` 按钮）。
  - **Android 移动端 / 窄屏**：保持紧凑两行融合控制卡片（`topControlCard`）与三引擎结果列表，同时在设置页“数据与隐私”提供 `查看运行记录` 入口。
- 历史、设置位于 Windows EXE 同级或 Android 应用私有目录 `lysia.sqlite`，保持本地便携。不得擅自改为云存储或破坏旧库兼容。

## 结构与数据流

- `lib/main.dart`：初始化、便携存储、桌面窗口与 `--verify-dir` / `--verify-output` / `--verify-file` 测试入口（`windows/runner/main.cpp` 在带 `--verify-output=` 参数时跳过单实例互斥锁以便自动化验证）。
- `lib/brand.dart`：品牌名（`聆汐 · Lysia`）与版本号常量 `appVersion = '0.3.4'`。
- `lib/controller.dart`：采集状态、定时识别（全新安装默认再次识别间隔 `0` 秒，支持自定义 `0~3600` 秒；初始采集整秒展示，采满提交及等待下一轮时显示 `音频采集完毕`）、静音过滤、结果与历史；通过会话编号丢弃暂停后的过期结果，支持 Android 与 Windows 双端内录切换与权限恢复。
- `lib/recognition.dart`：HTTP 请求（使用默认 `HttpClient()`，不得硬编码本地代理端口）、三引擎并行调度、取消与响应解析。并行启动后再统一等待，不能改回顺序回退。
- `lib/shazam.dart`：**洁净室纯 Dart 实现**的 Shazam 声学指纹特征提取与签名序列化（基于 **MIT 许可**的 `shazamio-core` v2.1.0 / `ShazamIO` 规范）。**严禁引入 `marin-m/SongRec` 或 `BayernMuller/vibra` 等 GPL-3.0 衍生代码。**
- `lib/lx_music.dart`：洛雪播放器插件模块，依据 **Apache-2.0** 的 `lx-music-desktop` / `lx-music-mobile` URL Scheme 规范生成 `lxmusic://music/searchPlay`、`playLater`、`search` 链接，调用原生检测与跳转。
- `lib/fingerprint.dart`：通过 `flutter_inappwebview`（`^6.2.0-beta.3`）在无头 WebView 中运行 `afp.js` / `afp.wasm.js` 计算网易云指纹。优先加载外部 `plugins/netease/`，默认回退内置 `assets/afp/`。
- `lib/audio.dart`、`lib/storage.dart`、`lib/home_page.dart`、`lib/palette.dart`、`lib/effects.dart`：原生音频桥接、SQLite 持久化（500 条上限合并连续命中）、UI 与亚克力控制。
- `windows/runner/*`：WASAPI loopback 内录（`audio_capture.*`）、Media Foundation + `stb_vorbis.c` 解码（`audio_decode.*`、`vorbis_decode.cpp`）、平台通道/托盘/文件选择/洛雪检测（`flutter_window.*`）、入口单实例与验证参数放行（`main.cpp`）。
- `android/app/src/main/kotlin/io/lysia/tingjian/*`：`MainActivity.kt`、`AudioCaptureService.kt`、`AudioDecoder.kt`。

## 开发与构建

已验证工具链：Flutter 3.50 / Dart 3.14（来自环境变量 `PATH`）、Visual Studio 2026 C++ 桌面工具、Windows SDK、NuGet CLI、JDK 25（Temurin）、Android SDK（`platforms;android-36`、`build-tools;36.0.0`、`ndk;28.2.13676358`）。

1. `flutter pub get`
2. `flutter analyze`
3. `flutter test`
4. Windows 打包：`powershell -ExecutionPolicy Bypass -File tool/build_windows.ps1`
5. Android 打包：`powershell -ExecutionPolicy Bypass -File tool/build_android.ps1`

两个构建脚本都会从 `PATH` 查找 `flutter`，要求 `assets/afp/afp.js` 与 `assets/afp/afp.wasm.js` 就位，并将最终产物严格输出到项目所属文件夹内的 `..\outputs\`；若外层物理路径含非 ASCII 字符，Windows 脚本会临时使用 `subst` 将 `..\.build` 映射为纯英文盘符并在结束后卸载，Android 脚本会因 Gradle/AOT 限制而在 `%TEMP%` 使用瞬时英文暂存目录并在结束后自动删除（不在项目外遗留文件）。Windows 产物输出到 `..\outputs\聆汐-Lysia-v<version>-Windows-x64`，Android APK 输出到 `..\outputs\聆汐-Lysia-v<version>-Android.apk`。

## 验证方法与已验证范围

- `test/core_test.dart` 覆盖 WAV 重采样、平台空响应与解析、并行屏障/单侧失败/取消、SQLite 迁移与合并持久化、自定义检查间隔、Windows 最小窗口桌面端 `v0.2.0` 卡片与运行记录按钮、移动端紧凑两行卡片及不溢出布局、Shazam 二进制头以及洛雪 `lxmusic://` URI 构造。
- `tool/verify_windows.py` 接受 EXE、显式提供的公共 WAV 与独立报告目录（`--verify-dir`），用于自动化验证文件识别与本机播放，不得改成扫描用户目录。
- 每次修改后务必重新运行 `flutter analyze`、`flutter test` 与实际打包验证（检查 Windows 与 Android 产物内置三引擎均正常、且打包目录下不含 `.sqlite*` 个人库），再据实报告测试结果。

## 发布、许可与隐私边界

- **原创代码许可**：**PolyForm Noncommercial License 1.0.0**（非商业使用、修改与再分发，禁止商用；准确称为“源码可用”而非 OSI 开源）。分发必须保留 `LICENSE` 与声明 `Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.`。
- **第三方与接口协议**：`lib/shazam.dart` 洁净室依据 MIT 的 `shazamio-core` v2.1.0 编写；酷狗协议参考 Apache-2.0 的 `LX-N-X-Music`；洛雪插件遵循 Apache-2.0 的 `lxmusic://` Scheme；网易云请求结构与 AFP 运行文件来源详见 `THIRD_PARTY.md` 与 `assets/afp/README.md`。
- **仓库清洁度**：`assets/afp/afp.js` 与 `assets/afp/afp.wasm.js` 已纳入源码跟踪；仍不得提交 `build/`、`.dart_tool/`、`android/.gradle/`、`android/local.properties`、`outputs/`、`.build/`、`.sqlite*`、测试音频或任何私钥/凭据。
- **隐私约束**：采集均由用户手动触发；酷狗接收短 PCM 片段，Shazam 与网易云接收声学指纹；接口均为客户端公开或逆向协议，不保证长期可用，也不附带平台授权。
