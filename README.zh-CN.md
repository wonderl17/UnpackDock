# UnpackDock

把散落在多个项目里的浏览器扩展整理到一个文件夹。你可以在同一处找到构建目录、修复失效链接，再把需要的扩展拖到浏览器里加载。

[下载版本](https://github.com/wonderl17/UnpackDock/releases) · [English](README.md) · macOS 14 及以上 · SwiftUI · MIT

![UnpackDock 的示例插件库、加载目录和软链接](Docs/library-zh.png)

## 安装

适用于 macOS 14 及以上，支持 Apple 芯片和 Intel 芯片的 Mac。下载 [UnpackDock-macOS.dmg](https://github.com/wonderl17/UnpackDock/releases/latest/download/UnpackDock-macOS.dmg)。打开磁盘映像，把 **UnpackDock** 拖进「应用程序」，推出磁盘映像后从「应用程序」启动。

**首次打开时**，macOS 可能会拦截应用。DMG 未签名，应用仅含本地临时签名，没有 Developer ID 签名，也未经过 Apple 公证。仅在你信任下载来源时，按 [Apple 的说明](https://support.apple.com/zh-cn/102445) 前往「系统设置 → 隐私与安全性 → 仍要打开」。

你也可以[从源码构建](#开发)。

## 快速上手

1. 选择一个专门存放软链接的文件夹作为插件库。已有的软链接会直接显示。普通文件和文件夹保持原状。
2. 拖入项目文件夹或按 **⌘N**，可以一次选择多个。程序优先推荐 **.output/chrome-mv3** 和 **dist** 等构建目录。同名扩展默认选中一个可用版本，你可以自行改选。
3. 确认后批量创建软链接。遇到同名文件会自动加上序号，原文件留在项目里。
4. 在浏览器打开 **chrome://extensions**，开启开发者模式。从左侧列表或详情卡片拖入扩展，每次一个。也可以按 **⇧⌘C** 复制加载路径，点击「加载已解压的扩展程序」，再按 **⇧⌘G** 粘贴路径。详见 [Chrome 开发文档](https://developer.chrome.com/docs/extensions/get-started/tutorial/hello-world#load-unpacked)。

拖拽和复制使用真实的构建目录。原位置重新构建后，按需在浏览器里重新加载扩展。构建目录搬家后，可以用「重新关联」修复链接。浏览器中已加载的路径不会随链接变化，需要另行选择新目录。

## 文件和隐私

- 插件库是普通文件夹，卸载应用后依然可用。程序在本机偏好设置中记住最近使用的插件库路径。按 **⌘O** 可切换。启动时也可指定目录，例如 `open dist/UnpackDock.app --args --library "/绝对路径/插件库"`。
- 顶层所有可见软链接都会显示，包括失效的链接。请使用专用目录。移除时会先确认，只解除所选链接，保留目标目录。
- 切回应用或按 **⌘R** 时刷新。程序检查清单、后台脚本、弹窗、图标和内容脚本等常用文件，跳过通配符资源和外部网址。检查通过仍需在浏览器里验证兼容性，请只加载可信项目。
- 只在你发起扫描后搜索，最多向下扫描 8 层、12,000 个目录。跳过嵌套软链接、常见依赖目录及大多数隐藏目录，保留 **.output**。找不到构建时可以缩小扫描范围。
- 应用不读取浏览器配置，不执行插件代码，不联网，也不采集使用数据。浏览器中的安装、启用和刷新由你控制。

## 开发

使用 Xcode 15 或更高版本及 macOS SDK。项目没有第三方依赖。

```sh
git clone https://github.com/wonderl17/UnpackDock.git
cd UnpackDock
swift test --filter LibraryTests
./Tools/build-app.sh
open dist/UnpackDock.app
```

**Sources/LibraryKit** 负责发现构建、检查文件和维护链接。**Sources/UnpackDock** 提供原生界面。脚本默认按本机架构生成临时签名的应用。运行 `./Tools/build-app.sh --dmg` 可生成通用安装包。设置环境变量 `UNPACKDOCK_SIGN_IDENTITY` 为本机 Developer ID Application 签名身份的名称，即可用该身份签名。如需公证，可另行申请 [Apple 公证](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)。

修改链接逻辑时，请在临时目录中添加对应测试。示例使用虚构数据，避免包含真实插件代码、浏览器配置或个人路径。

[MIT 许可](LICENSE)
