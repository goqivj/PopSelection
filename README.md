# PopSelection

一款适用于 Apple 芯片 Mac 的划词工具。拖选文字或双击单词后，在光标旁用图标选择操作。按住 Option 松开鼠标即可跳过一次。

## 使用

需要 macOS 27 或更高版本。可从 [Releases](https://github.com/goqivj/PopSelection/releases) 下载应用，或在本机编译。发行包采用临时签名，未经 Apple 公证。若系统拦截下载的应用，建议检查源码后本地构建。

打开应用，在体验页选择示例单词。跨应用划词需要在「系统设置 → 隐私与安全性 → 辅助功能」中允许 PopSelection。未提供选文的应用可以先手动复制，再从菜单栏选择「处理剪贴板文字」。

- 内置复制、欧路词典、搜索、翻译、学术搜索、文本整理和打开链接等 13 项操作。欧路查词需要单独安装欧路词典。
- 在「工具栏」勾选功能，使用箭头排序。每页最多 7 个图标，点省略号翻页。悬停可查看说明。
- 在「添加网站」中输入名称、选择图标，将 HTTPS 搜索地址中的关键词替换为 `{text}`，例如 `https://pubmed.ncbi.nlm.nih.gov/?term={text}`。只添加你信任的网站。

## 隐私

应用在划词后通过辅助功能读取所选文本，不保存选文历史。复制和文本转换会写入系统剪贴板。点击在线操作时，默认浏览器会把选文发送给相应网站，网址可能留在浏览历史中。欧路操作通过 [URL Scheme](https://docs.eudic.net/1/jin-jie-gong-neng/url-scheme) 把选文交给本机词典。请避免将敏感信息发送给外部服务。

## 从源码构建

测试环境为 macOS 27.3、Swift 6.4.4 和 macOS SDK 27.3。使用系统框架，无第三方包依赖。浮窗测试需要图形桌面。

```sh
out="$(mktemp -d)"
./scripts/build.sh "$out"
"$out/PopSelection.app/Contents/MacOS/PopSelection" --test
./scripts/test-panel.sh "$out"
open "$out/PopSelection.app"
```

发行版标识为 `io.github.goqivj.PopSelection`。早期本地版本的偏好设置不会自动迁移，安装后可能需要重新授权。请避免同时运行两个版本。
