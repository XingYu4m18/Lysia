# 聆汐 · Lysia

> **当前版本**：`v0.3.5`（Pre-release 预览版） · **平台**：Windows x64 / Android 10+ · **技术栈**：Flutter + 原生 Win32 / Android MediaProjection

一款轻量、简洁的跨平台听歌识曲应用，支持 **Windows 桌面端** 与 **Android 端**。采用系统内录与麦克风双采集模式，内置网易云 + 酷狗双识别引擎，当前处于 `0.x` 预览版迭代阶段。

## v0.3.5 更新亮点

- **6 大国内音乐平台快捷跳转**：识别结果支持一键跳转 **网易云音乐、QQ 音乐、Apple Music、酷我音乐、酷狗音乐、汽水音乐**（优先协议 Scheme 直达客户端，未安装时自动回退网页搜索）。
- **Windows 原生托盘悬浮胶囊**：最小化至托盘时支持原生 Win32 半透明悬浮胶囊，实时展示当前识别状态，单击即可开始/停止识曲。
- **跨平台核心能力**：
  - Windows 端支持 WASAPI Loopback 系统内录与麦克风采集，纯绿色便携运行。
  - Android 端支持 Android 10+ 系统媒体内录（MediaProjection）与麦克风识曲。
  - 网易云 / 酷狗双引擎音频指纹并发识别与结果去重，附带识别历史记录。

## 下载与使用（Pre-release）

当前 `0.x` 所有版本均为预览版，请前往 [Releases](https://github.com/XingYu4m18/Lysia/releases) 获取最新构建：

### Windows 端
1. 下载 `Lysia-v0.3.5-Windows-x64.zip` 并完整解压到有写入权限的目录（保留全部 DLL 与 `data/` 目录）。
2. 双击运行 `lysia.exe` 即可使用。

### Android 端
1. 下载并安装 `Lysia-v0.3.5-Android.apk`（系统媒体内录需 Android 10+）。

## 从源码构建

环境要求：Flutter 3.x / Dart 3.x、Windows 需 Visual Studio C++ 桌面工具链、Android 需 JDK 17+ 与 Android SDK。

```powershell
Set-Location app
flutter analyze
flutter test

# Windows 便携版构建（输出至 ../output/聆汐-Lysia-v<version>-Windows-x64/）
powershell -ExecutionPolicy Bypass -File tool/build_windows.ps1

# Android APK 构建（输出至 ../output/聆汐-Lysia-v<version>-Android.apk）
powershell -ExecutionPolicy Bypass -File tool/build_android.ps1
```

> 本地构建产物统一放在根目录 `output/` 且不自动生成 `.zip` 压缩包；仅在发布 GitHub Release 时临时打包上传。

## 目录结构

```text
聆汐/
├── app/                     # Flutter 工程主体
│   ├── lib/                 # Dart 源码（UI、双引擎识别、平台跳转、历史存储）
│   ├── windows/             # Windows 原生 Runner（Win32 托盘悬浮窗、WASAPI 采集）
│   ├── android/             # Android 原生宿主（MediaProjection 内录、权限配置）
│   ├── assets/afp/          # 音频指纹 JS/WASM 资源
│   ├── test/                # Flutter / Dart 单元测试
│   └── tool/                # build_windows.ps1 / build_android.ps1 构建脚本
├── docs/                    # 版本更新说明、接口核查与验证记录
├── output/                  # 本地构建交付产物（git 忽略）
├── .build/                  # 非 ASCII 路径临时构建暂存目录（git 忽略）
├── AGENTS.md                # AI / 开发者接手约定与目录放置规范
└── README.md                # 项目说明
```

## 开源致谢

- 酷狗识别协议参考 `LX-N-X-Music`（Apache License 2.0）。
