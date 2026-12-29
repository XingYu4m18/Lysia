# AGENTS.md — 聆汐 · Lysia

本文件面向后续接手 `聆汐 · Lysia` 的 AI Agents 与开发者，约定目录放置规范、版本同步规则、构建验证命令与发版流程。

## 1. 仓库与版本约定

- **GitHub 仓库**：`XingYu4m18/Lysia`（本地目录名 `聆汐`）。
- **产品名称与版本**：固定为「聆汐 · Lysia」，当前版本 `0.3.5+8`。
- **版本同步规则**：修改版本号时必须同步更新 `app/pubspec.yaml`、`app/lib/brand.dart`（`appVersion`）与 `app/使用说明.txt`（Windows `Runner.rc` 与 Android `build.gradle.kts` 自动继承 `pubspec.yaml`）。
- **预览版策略**：在正式进入 `1.0.0` 前，**所有 `0.x` GitHub Release 一律标记为 `Pre-release`（`prerelease: true`）**。

## 2. 目录与文件放置规范（强制遵守）

| 路径 | 职责与放置规则 | Git 跟踪 |
| :--- | :--- | :--- |
| `app/lib/` | Flutter/Dart 核心源码（`main.dart`、`brand.dart`、`recognition.dart`、UI 页面、平台跳转与本地存储）。 | 跟踪 |
| `app/windows/` | Windows 原生 C++/Win32 代码（单实例互斥锁、WASAPI 采集、托盘悬浮胶囊等）。 | 跟踪 |
| `app/android/` | Android Kotlin/Java 宿主代码与 Gradle 配置（MediaProjection 内录等）。 | 跟踪 |
| `app/assets/afp/` | 音频指纹核心资源 `afp.js` 与 `afp.wasm.js`，必须保留在源码跟踪中。 | 跟踪 |
| `app/tool/` | 自动化构建脚本（`build_windows.ps1`、`build_android.ps1`），新增构建/发布脚本统一放此处。 | 跟踪 |
| `app/test/` | Dart / Flutter 单元测试，功能改动后必须运行 `flutter test` 确保全绿。 | 跟踪 |
| `docs/` | Release notes、验证记录、接口调研与设计文档统一归档在 `docs/`，禁止在根目录堆放临时说明文档。 | 跟踪 |
| `output/` | **统一本地构建输出目录**：Windows 产物放 `output/聆汐-Lysia-v<version>-Windows-x64/`，Android 产物放 `output/聆汐-Lysia-v<version>-Android.apk`。本地构建**禁止**生成 `.zip` 压缩包。 | 忽略 |
| `.build/` / `app/build/` / `app/.dart_tool/` / `app/android/.gradle/` / `app/android/local.properties` | 构建缓存与中间目录，禁止提交。 | 忽略 |

## 3. 常用构建与验证命令

```powershell
Set-Location app
flutter pub get
flutter analyze
flutter test

# 构建 Windows Release（输出至 ..\output\聆汐-Lysia-v<version>-Windows-x64）
powershell -ExecutionPolicy Bypass -File tool/build_windows.ps1

# 构建 Android Release APK（输出至 ..\output\聆汐-Lysia-v<version>-Android.apk）
powershell -ExecutionPolicy Bypass -File tool/build_android.ps1
```

> 路径处理机制：若项目物理路径含中文字符，`build_windows.ps1` 会在项目内 `.build/app` 通过临时 `subst` 英文盘符完成构建并在结束后卸载；`build_android.ps1` 会在系统 `%TEMP%` 瞬时暂存并在结束后自动清理，不在项目外遗留文件。

## 4. 发版规范

1. 确保 `flutter analyze` 0 问题、`flutter test` 全部通过，且 Windows / Android 双端均已通过 `tool/` 脚本成功构建。
2. 仅在发版时于系统临时目录将 `output/聆汐-Lysia-v<version>-Windows-x64` 打包为 `Lysia-v<version>-Windows-x64.zip`，连同 `Lysia-v<version>-Android.apk` 与 `SHA256SUMS.txt` 一并上传至 GitHub Release（`0.x` 版本一律设 `prerelease: true`）。
