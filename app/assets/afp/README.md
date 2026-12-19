# 网易云音频指纹组件

本目录包含网易云识曲所使用的前端声学指纹运行组件 `afp.js` 与 `afp.wasm.js`，已直接纳入源码仓库，并在构建 Windows 与 Android 安装包时统一内置打包（不再区分公开版与完整版）。

如需在已安装程序中使用自定义版本覆盖内置组件，可将两个文件放到对应目录的 `plugins/netease/` 下重启软件（程序优先加载外部目录，其次回退到内置资产）：

- Windows：`lysia.exe` 同级目录 `plugins\netease\`
- Android：应用私有数据目录 `plugins/netease/`

组件来源与校验信息（用于复现与核对）：

- 参考项目：<https://github.com/NeteaseCloudMusicApiEnhanced/api-enhanced>
- 核对提交：`75bf2e5ca209f4f1b3f822fa65d9f7b67e4b53ec`
- 原路径：`public/audio_match_demo/afp.js`、`public/audio_match_demo/afp.wasm.js`
- 上游说明：引用了 `mos9527/ncm-afp` 与网易云浏览器扩展实现

已验证文件 SHA-256：

| 文件 | SHA-256 |
| --- | --- |
| afp.js | 3776F3122D8A516D716EC00F55C24B919F03A2FB4BB009191007327170D33763 |
| afp.wasm.js | 4926A6D69527A1AFBC7F7D120B9C21947E677D80C484C8B65572FA7D4CE3B99F |
