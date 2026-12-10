# 更新记录

## v0.3.2

- **Android 端采集缓冲与显示对齐 6 秒**：将 `AudioCaptureService.kt` 环形缓冲容量由 `12` 秒调整为 `6` 秒（与 6 秒快照窗口一致），首页顶部卡片改为显示 `已采集 x.x / 6 秒`（上限截断为 `6.0 / 6 秒`），并同步调整 Android 隐私说明为最近 6 秒内存缓存。
- **双端默认检查间隔改为 6 秒**：Windows 与 Android 全新安装时默认检查间隔由 `20` 秒改为 `6` 秒（已有用户本地数据库中的自定义间隔保持不变）。

## v0.3.1

- **Windows 端方案 A 回滚与体验修复**：
  - Windows 桌面端首页顶部恢复 `v0.2.0` 经典状态卡片（绿/暖黄状态点、状态标题、实时详情提示、音量波形条、`开启自动识曲` / `识别一次` / `导入音频`、6 秒进度条），并在右侧恢复 `聆听设置` 面板与 `查看运行记录` 弹窗按钮。
  - 保留三引擎并行分列结果展示与一键 `洛雪播放` 插件；Android 移动端继续保留两行紧凑控制卡片，并在设置页提供运行记录查看入口。
  - 移除 `RecognitionService._request()` 中硬编码的 `127.0.0.1:7890` / `10809` 代理设置，恢复标准 `HttpClient()` 网络请求行为。
- **统一单一完整版与源码同步**：
  - 取消 `.gitignore` 对 `assets/afp/afp.js` 与 `assets/afp/afp.wasm.js` 的忽略，将网易云指纹组件直接提交至源码仓库。
  - 移除 Windows 与 Android 构建脚本中的 `-PublicRelease` 公开版区分，双端统一打包包含网易云、酷狗与 Shazam 的单一完整版本。
  - 更新构建脚本以从 `PATH` 读取 `flutter`（适配 `D:\Environment`），并将所有构建暂存与输出产物严格保留在项目所在文件夹内。

## v0.3.0

- **新增 Android 端完整支持**：基于 `MediaProjection`（`AudioPlaybackCapture`）实现 Android 10+ 系统媒体内录（默认拉起应用/屏幕共享授权窗），兼容麦克风采集，并以原生 `MediaCodec`/`MediaExtractor` 支持本地音频文件导入识别。
- **新增 Shazam 洁净室识别引擎**：纯 Dart 实现 Shazam 声学指纹（依据 MIT 许可的 `shazamio-core` v2.1.0 协议规范洁净室编写，含 `8 kHz -> 16 kHz` 重采样、RFFT、频带峰值提取与 CRC32 签名序列化，不含任何 GPL-3.0 衍生代码）。
- **接入洛雪音乐播放器插件**：桌面版与安卓版结果卡片新增一键 `洛雪播放`（支持 `searchPlay` / `playLater` / `search` 动作），支持自动检测 `lxmusic://` 协议或指定程序路径。
- **紧凑两行首页与图标统一**：移动端融合控制卡片并统一 Windows `.ico` 与 Android 自适应图标。

## v0.2.0

- 软件正式命名为“聆汐 · Lysia”。
- 默认并行请求网易云与酷狗，保留双平台候选，支持单侧失败后的结果保留。
- 增加 MP3、FLAC、OGG Vorbis、AAC、M4A、WMA 导入，保留 WAV 与系统声音内录。
- 历史和设置存放在 EXE 同级，支持旧版默认目录数据复制迁移。
- 橙白、暖黄配色，收紧首页布局，增加可关闭的亚克力效果。
- 原创代码采用 PolyForm Noncommercial 1.0.0；新增 AGENTS.md 开发交接。
