# 听见 Windows v0.1.0 验证记录

日期：2026-11-15。环境：Windows 11 x64，Flutter 3.50.0 / Dart 3.14.0，Visual Studio 2026，Edge WebView2 Runtime。

- Release 构建成功，便携包包含 Flutter 引擎、SQLite、WebView2 Loader 和 Visual C++ 运行库。
- flutter analyze：无问题。
- flutter test：6 项通过，覆盖 WAV 校验/重采样、服务空结果、回退、取消识别、历史合并/持久化和 900×640 最小窗口布局。
- 打包程序文件识曲：本地 WAV 转为 6 秒音频，网易云和酷狗均返回 Gloria Gaynor / I Will Survive。
- 打包程序系统内录：播放公开测试音频，WASAPI 获得扬声器输出；约 9 秒采样积累 72000 个 8 kHz 单声道样本，6 秒快照被两家接口正确识别。
- GUI 自动识曲：通过界面开启后自动显示真实歌名、歌手、专辑及多候选；点击暂停后回到未采集状态。
- GUI 页面：主界面、历史页和设备/引擎设置页已检查。
- 窗口关闭后进程留在托盘；再次运行恢复同一窗口；应用内退出后进程结束。
- GUI 验证生成的测试歌曲历史已清除；公开音乐样本不随便携包分发。

原始端到端测试响应：verification/file-recognition.json 和 verification/system-loopback.json。测试采用同一首公开样本，尚未进行大规模中文曲库、复杂噪声、变速变调、其他电脑或长时间稳定性验证。真实托盘通知是否弹出还受 Windows 通知设置影响。

源码位于 ../app；构建与使用说明位于 ../app/README.md。当前为本地试用版本，不包含安卓、洛雪集成和自建服务器。
