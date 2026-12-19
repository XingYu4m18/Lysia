# 聆汐 · Lysia v0.3.2

调整 Android 采集缓冲与显示为 6 秒，并将 Windows 与 Android 全新安装的默认自动识曲间隔统一设为 6 秒。

## 下载与校验

- `Lysia-v0.3.2-Windows-x64.zip`：Windows x64 便携绿色版（内置 `afp.js` / `afp.wasm.js`，开箱即用网易云 + 酷狗 + Shazam 三引擎）。
- `Lysia-v0.3.2-Android.apk`：Android 安装包（`versionName=0.3.2`、`versionCode=5`，Android 10+ 支持系统媒体内录与三引擎识别）。
- `SHA256SUMS.txt`：发布产物 SHA-256 校验值。

## 本版更新

1. **Android 端采集缓冲与显示统一为 6 秒**
   - 将 [AudioCaptureService.kt](https://github.com/XingYu4m18/Lysia/blob/main/android/app/src/main/kotlin/io/lysia/tingjian/AudioCaptureService.kt) 中的 `RING_SECONDS` 从 `12` 改为 `6`，避免内存缓冲随等待时间继续累加至 `12.0` 秒。
   - 移动端首页控制卡片监听时改为显示 `已采集 x.x / 6 秒`（上限截断在 `6.0 / 6 秒`），与实际 6 秒识曲窗口和桌面端提示保持一致。
2. **全新安装默认识别间隔调整为 6 秒**
   - Windows 与 Android 全新安装时默认检查间隔由 `20` 秒改为 `6` 秒；已有用户本地数据库保存的自定义间隔不受影响，仍可在设置页调整为 `6~3600` 秒。
