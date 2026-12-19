聆汐 · Lysia 首个公开 Windows x64 预览版。

## 下载与运行

下载 `Lysia-v0.2.0-Windows-x64.zip`，完整解压后运行 `lysia.exe`。压缩包约 13.4 MiB。`SHA256SUMS.txt` 提供校验值。

## 功能

- 系统声音内录、自动识曲、单次识别与文件导入。
- WAV、MP3、FLAC、OGG Vorbis、AAC、M4A、WMA 音频样本已验证。
- 网易云与酷狗并行调度，保留各自候选，一家失败仍保留另一家的成功结果。
- EXE 同级保存历史和设置，旧版默认目录数据复制迁移。
- 橙白、暖黄紧凑界面，可关闭的亚克力效果，托盘常驻。

## 重要：公开包中的网易云组件

**公开包可直接使用酷狗。网易云识别需要自行补齐本地 AFP 组件。**

这两个第三方文件的分发授权尚未确认，因此公开源码与二进制均不包含它们。请仅在有权使用并信任文件的前提下，将 `afp.js` 和 `afp.wasm.js` 放入 EXE 同级的 `plugins/netease/`，重启后启用网易云。组件会作为代码执行。

尚未准备组件时，建议在设置中选择酷狗；默认并行模式也能返回酷狗结果，运行记录会提示网易云缺少组件。详情与文件校验值见仓库 [组件说明](https://github.com/XingYu4m18/Lysia/blob/main/assets/afp/README.md)。

## 验证与限制

- 静态检查通过，8 项自动测试通过。
- 本次公开包：无 AFP 时酷狗真实识别通过，补齐本地 AFP 后双平台真实识别通过。
- 本次公开包：真实 WASAPI 系统内录及酷狗识别通过。
- OGG 支持 Vorbis，暂不支持 Opus；其他特殊编码依赖 Windows 媒体组件。
- 需要联网；网易云指纹计算还需要系统 WebView2 Runtime。亚克力效果受系统环境影响。
- 当前仅 Windows x64，Android 与洛雪集成尚未实现。
- 下载包不含个人数据库、缓存和测试音乐。

## 许可与交接

原创代码采用 **PolyForm Noncommercial 1.0.0**：允许许可规定的非商业使用、修改和再分发，商业用途不在授权范围内。属于源码可用，并非 OSI 开源。第三方组件保留原许可，详见仓库 LICENSE 与 THIRD_PARTY.md。

Required Notice: Copyright (c) 2026 XingYu4m18. Lysia / 聆汐.

后续接手说明见仓库 [AGENTS.md](https://github.com/XingYu4m18/Lysia/blob/main/AGENTS.md)。
