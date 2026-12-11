# ChromeTopGuard · Chrome 顶栏防误触

在 Mac 上使用 Chrome 全屏和侧边标签页时，鼠标擦过屏幕上沿，三个窗口按钮所在的空白栏就会弹出来，挤动地址栏。ChromeTopGuard 是一个用 Swift 编写的 macOS 菜单栏应用。它会把指针暂时停在触发区下方，让你可以直接点地址栏。

| 你的操作 | 顶栏的反应 |
| --- | --- |
| 快速触顶后移开 | 保持收起，取消计时 |
| 在顶部停留 1 秒 | 自动展开 |
| 按住 Control 触顶，或等待时按下 Control | 立即放行 |
| 切换到其他应用或退出原生全屏 | 暂停拦截 |

ChromeTopGuard delays the macOS window controls in full-screen Google Chrome. Hold Control or rest the pointer at the top edge for one second to reveal them. It runs locally and requires Accessibility permission. No browser extension is needed.

## 从源码安装

需要 macOS 13 或更高版本、正式版 Google Chrome，以及带 Swift 5.7 或更新编译器的 Xcode 或 Command Line Tools。项目不依赖第三方软件包。当前提供源码，编译时会为本机架构生成一个本地签名的应用。

1. 如果还没安装开发工具，在终端运行 `xcode-select --install`，等安装完成。
2. 在终端运行以下命令。也可以从 GitHub 下载源码 ZIP，解压后进入项目目录，从第三行开始执行。

```sh
git clone https://github.com/Livesuicitus/ChromeTopGuard.git
cd ChromeTopGuard
bash build.sh test
bash build.sh
open -R .build/ChromeTopGuard.app
```

3. 将访达选中的 `ChromeTopGuard.app` 复制到「应用程序」或个人目录下的「应用程序」（`~/Applications`），从这个固定位置打开它。应用以菜单栏图标运行，没有主窗口。
4. 在「系统设置 → 隐私与安全性 → 辅助功能」允许 ChromeTopGuard 控制电脑。部分系统版本将此开关列在「设备控制和数据访问」中。只有在你信任源码和构建产物时才授予这项权限。

## 日常使用

点菜单栏的向上箭头，可以查看状态和最近一次操作，也可以暂停、恢复或退出。放行后向下移出顶部区域，下次触顶会重新计时。

**登录自启可选。** 在「系统设置 → 通用 → 登录项与扩展 → 登录时打开」点「＋」，选择已安装的 `ChromeTopGuard.app`。应用本身不会添加登录项。想取消自启，选中这一项并点「－」即可。

## 适用范围

- 前台应用须为正式版 Google Chrome，窗口须具有 macOS 原生全屏属性。工具不更改标签页布局，对横排标签页的原生全屏窗口也生效。
- 普通窗口、填充窗口、其他应用和其他屏幕不触发。切换窗口或全屏状态时，识别可能需要约 0.2 秒。
- 拦截位置按当前屏幕的菜单栏和刘海区域计算。进入同一位置的系统菜单栏也会有相同的等待时间，按住 Control 可以立即进入。
- 工具需要辅助功能权限来判断窗口状态和调整指针位置。它检查前台应用、窗口几何位置、鼠标事件和 Control 修饰键状态。程序不读取网页内容，不记录键入内容，也不联网。

## 验证与更新

`bash build.sh test` 检查作用范围、多屏坐标、计时、取消和 Control 放行，运行时不会移动真实鼠标。

实机复测可以在全屏空白页上进行。先快速触顶后移开，再停满一秒，最后移开并按住 Control 触顶。只有后两次应展开顶栏。切换到普通窗口或其他应用后，菜单栏图标应显示待机。

更新时先从菜单栏退出旧版，再替换同一位置的应用。构建脚本使用本地临时签名。若重新构建后权限开关显示已开启，应用却仍在等待授权，请在辅助功能列表中移除旧条目，重新添加安装位置的应用。

## 卸载

1. 点菜单栏向上箭头，选择「退出」，鼠标立即恢复原有行为。
2. 如果设置过登录自启，从「登录时打开」列表移除 ChromeTopGuard。
3. 在「隐私与安全性」中关闭或移除 ChromeTopGuard 的辅助功能权限。
4. 在访达把已安装的 `ChromeTopGuard.app` 移到废纸篓。源码和本地构建目录可以按需另行删除。无需更改 Chrome 设置。

## 许可

[MIT](LICENSE)
