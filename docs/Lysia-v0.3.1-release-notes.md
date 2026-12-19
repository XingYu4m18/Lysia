# 聆汐 · Lysia v0.3.1

跨平台（Windows x64 / Android 10+）统一完整版发布：Windows 端采用**方案 A** 回滚桌面控制卡片与默认网络请求行为，同时双端源码及安装包均直接内置网易云音乐 AFP 组件（`assets/afp/afp.js` 与 `assets/afp/afp.wasm.js`）、酷狗音乐与 Shazam 三引擎，不再区分公开版与完整版。

## 下载与校验

- `Lysia-v0.3.1-Windows-x64.zip`：Windows x64 便携绿色版（含 `lysia.exe`、运行时 DLL、内置 `afp.js` / `afp.wasm.js`、完整许可与使用说明），解压至有写入权限目录直接运行。
- `Lysia-v0.3.1-Android.apk`：Android 安装包（`versionName=0.3.1`、`versionCode=4`，Android 10+ 支持系统媒体内录，兼容麦克风收音，内置三引擎）。
- `SHA256SUMS.txt`：发布产物 SHA-256 校验值。

## 本版改进与修复

1. **Windows 端方案 A 回滚与识别修复**
   - 首页顶部还原为 `v0.2.0` 桌面状态卡片（状态指示点、状态标题、实时详情提示、音量波形条 `WavePainter`、`开启自动识曲` / `识别一次` / `导入音频`、6 秒进度条），并在右侧恢复 `聆听设置` 面板与 `查看运行记录` 弹窗按钮。
   - 保留三引擎并列结果展示与一键 `洛雪播放` 插件。
   - 移除 `RecognitionService._request()` 中硬编码的 `127.0.0.1:7890` / `10809` 代理设置，恢复默认 `HttpClient()` 网络请求行为。
2. **源码仓与双端安装包统一内置网易云 AFP 组件**
   - 取消 `.gitignore` 对 `assets/afp/afp.js` 与 `assets/afp/afp.wasm.js` 的忽略及构建脚本 `-PublicRelease` 区分。
   - Windows 与 Android 统一打包单一完整版本，开箱即用网易云音乐、酷狗音乐与 Shazam 三引擎并行识别。
3. **Android 端保留紧凑交互并增加日志入口**
   - Android 移动端继续保留紧凑两行控制卡片，同时在“设置 -> 数据与隐私”中补充 `查看运行记录` 按钮。
4. **工程构建与路径适配**
   - 构建脚本 `tool/build_windows.ps1` 与 `tool/build_android.ps1` 从系统 `PATH` 自动读取 `flutter`（适配 `D:\Environment`），并将所有构建输出统一写入项目内的 `outputs/`。

## 开源与许可说明

- 原创代码采用 **PolyForm Noncommercial License 1.0.0**（`Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.`）。
- 第三方与接口参考（`shazamio-core` MIT、`LX-N-X-Music` Apache-2.0、`lx-music` URL Scheme Apache-2.0、`NeteaseCloudMusicApiEnhanced/api-enhanced` 及 `stb_vorbis.c`）详见 [THIRD_PARTY.md](https://github.com/XingYu4m18/Lysia/blob/main/THIRD_PARTY.md) 与 [assets/afp/README.md](https://github.com/XingYu4m18/Lysia/blob/main/assets/afp/README.md)。
