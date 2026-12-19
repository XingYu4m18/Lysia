# 聆汐 · Lysia v0.3.0

跨平台（Windows x64 + Android 10+）公开正式版：新增 **Android 端系统内录与文件识曲**、**洁净室自研 Shazam 引擎**、**洛雪音乐播放器插件联动**，以及**紧凑双行融合首页**。

## 下载与校验

- `Lysia-v0.3.0-Windows-x64.zip`（约 13.57 MiB）：Windows x64 便携绿色版（含 `lysia.exe`、运行时 DLL、完整许可与使用说明），解压至有写入权限目录直接运行。
- `Lysia-v0.3.0-Android-public.apk`（约 53.51 MiB）：Android 安装包（`versionName=0.3.0`、`versionCode=3`，Android 10+ 支持系统媒体内录，兼容麦克风收音）。
- `SHA256SUMS.txt`：发布产物 SHA-256 校验值。

## 验证与限制

- 静态检查通过（`flutter analyze` 无告警），`flutter test` 12 项自动化测试全部通过。
- 已确认两个公开产物均不含 `afp.js`、`afp.wasm.js` 与任何 `.sqlite*` 文件；洁净室重写的 `lib/shazam.dart` 已通过公共测试样本与 Shazam 接口端到端验证。

## 本版新增与改进

1. **Android 端完整落地**
   - Android 10+ 基于 `MediaProjection` + `AudioPlaybackCapture` 支持应用/全屏系统声音内录，直接拉起系统媒体投影授权框并规范管理生命周期；低版本或按需可切换麦克风收音。
   - 基于原生 `MediaCodec` + `MediaExtractor` 实现移动端音频文件导入解码识别。
2. **新增 Shazam 引擎（公开包开箱即用，无需外置组件）**
   - [lib/shazam.dart](https://github.com/XingYu4m18/Lysia/blob/main/lib/shazam.dart) 采用纯 Dart 洁净室编写，依据 **MIT 许可**的 `shazamio-core` v2.1.0 / `ShazamIO` 声学指纹协议与参数规范实现 RFFT、峰值筛选与 CRC32 签名，**严禁并彻底排除任何 GPL-3.0（SongRec / vibra）衍生代码**。
   - 公开包开箱即可使用 **酷狗音乐 + Shazam** 双平台并行识曲。
3. **接入洛雪音乐播放器插件（Windows + Android）**
   - 识别结果卡片提供一键 `洛雪播放`（支持 `searchPlay`、`playLater`、`search` 动作），通过 `lxmusic://` URL Scheme 联动桌面端或安卓端洛雪音乐。
4. **融合紧凑首页与跨端统一图标**
   - 将原自动识曲与聆听设置板块融合为**两行紧凑卡片**：第一行操作按钮，监听期间切换为 `暂停识曲`、`已采集 x.x 秒` 与弱信号提示 `音量小，不提交识别`；第二行暖色单行信息条汇总音源、检查间隔、引擎与洛雪状态。
   - 统一 Windows 与 Android 启动图标（无边缘杂色自适应图标）。

## 重要：公开包中的网易云组件说明

为遵循第三方组件许可边界，分发授权尚未确认的网易云 `afp.js` 与 `afp.wasm.js` **不包含在公开源码及下载包中**。

- 未补齐本地组件时：**酷狗与 Shazam 均开箱直接可用**，三引擎并行下会正常返回这两家结果；也可在设置页切换单引擎。
- 若你拥有合法使用权并信任这两个文件，可将其放入以下目录的 `plugins/netease/` 子目录后重启启用网易云：
  - Windows：`lysia.exe` 同级 `plugins\netease\`
  - Android：应用数据目录 `plugins/netease/`
- 文件来源与校验值核对见 [assets/afp/README.md](https://github.com/XingYu4m18/Lysia/blob/main/assets/afp/README.md)。

## 开源与接口协议声明

- **原创代码**：采用 **PolyForm Noncommercial License 1.0.0**（非商业使用、修改与再分发；禁止商用；属于源码可用，非 OSI 开源）。
  `Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.`
- **Shazam 指纹实现**：依据 **MIT** 许可的 `shazamio/shazamio-core` v2.1.0（Copyright (c) 2024 dotX12）与 `shazamio/ShazamIO`（Copyright (c) 2021 dotX12）洁净室编写，无 GPL-3.0 污染。
- **酷狗识别协议**：参考 **Apache-2.0** 许可的 `zhzipu/LX-N-X-Music` 请求格式实现。
- **洛雪音乐跳转**：参考 **Apache-2.0** 许可的 `lyswhut/lx-music-desktop` / `lx-music-mobile` `lxmusic://` URL Scheme，仅作外部协议拉起。
- **网易云接口包装**：参考 **MIT** 许可的 `NeteaseCloudMusicApiEnhanced/api-enhanced`；具体归属与完整文本详见仓库 [THIRD_PARTY.md](https://github.com/XingYu4m18/Lysia/blob/main/THIRD_PARTY.md) 与 [LICENSE](https://github.com/XingYu4m18/Lysia/blob/main/LICENSE)。

开发交接说明见仓库 [AGENTS.md](https://github.com/XingYu4m18/Lysia/blob/main/AGENTS.md)。
