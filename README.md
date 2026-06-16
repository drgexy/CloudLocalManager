# CloudLocal Manager

A lightweight macOS utility for inspecting cloud-managed file availability and
managing local copies in user-selected folders.

CloudLocal Manager is designed for people who keep large folders in iCloud Drive
and need a quick way to see which files are local, cloud-only, downloading,
uploading, pending upload, or synced.

![CloudLocal Manager icon](Assets/CloudLocalManager-1024.png)

## Features

- Scan a user-selected folder.
- Show file availability status.
- Download selected cloud-only files.
- Remove selected local copies through macOS system APIs.
- Reveal selected files in Finder.
- Scan only the current folder level by default for better performance.
- Optionally include subfolders.
- Optionally read file sizes.
- Stop an active scan.
- Switch the interface between English and Chinese.
- No analytics, telemetry, advertising SDKs, or remote logging.

## Why the Name Avoids "iCloud"

CloudLocal Manager can be used with iCloud Drive folders selected by the user,
but it is not an Apple product. The project name intentionally avoids using
Apple trademarks as the product name.

Apple, macOS, Finder, iCloud, and iCloud Drive are trademarks of Apple Inc.
This project is not created, sponsored, endorsed, certified, or affiliated with
Apple Inc. References to iCloud Drive are descriptive compatibility references
only.

## Requirements

- macOS 13.0 or later
- Apple Silicon Mac for the default build target
- Swift command line tools

The current script builds with:

```zsh
-target arm64-apple-macosx13.0
```

## Build

Clone the repository and run:

```zsh
./build.sh
```

The app will be created at:

```text
dist/CloudLocal Manager.app
```

The default build uses a local ad-hoc app seal so macOS can recognize the app
bundle. This does not use an Apple Developer certificate, provisioning profile,
or private signing material.

To run directly from source without building a distributable app bundle:

```zsh
./run.sh
```

To build directly into Downloads:

```zsh
APP_PATH="$HOME/Downloads/CloudLocal Manager.app" ./build.sh
```

If the repository is inside a cloud-synced folder, prefer building outside that
folder, for example into Downloads. Some file provider systems may add extended
attributes to `.app` bundles and interfere with local app validation.

If you want to distribute a double-clickable binary app to other users, sign it
with your own Apple Developer identity outside this repository:

```zsh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./build.sh
```

## Regenerate the Icon

The icon is generated from Swift/AppKit drawing code, so it can be reproduced
without external design tools:

```zsh
./scripts/generate_iconset.sh
```

This regenerates:

```text
Assets/CloudLocalManager-1024.png
Assets/CloudLocalManager.iconset/
Assets/CloudLocalManager.icns
```

## App Store Notes

The included `Entitlements-AppStore.plist` is a starting point for a sandboxed
Mac App Store build:

```xml
com.apple.security.app-sandbox
com.apple.security.files.user-selected.read-write
```

Before distribution through the Mac App Store, you must:

- Use your own reverse-DNS bundle identifier.
- Use valid Apple Developer distribution certificates.
- Test sandbox behavior thoroughly.
- Complete paid app agreements, tax, and banking setup if selling the app.
- Submit through Xcode Organizer, Transporter, or App Store Connect workflows.

This repository does not include private certificates, provisioning profiles, or
Apple account data.

## Privacy

CloudLocal Manager does not collect, store, transmit, sell, or analyze personal
data.

The app reads file metadata only inside folders selected by the user through the
macOS folder picker. File actions are performed locally through macOS system
APIs. See [PRIVACY.md](PRIVACY.md).

## Disclaimer

CloudLocal Manager is provided "as is" without warranty. Behavior may vary by
macOS version, account state, sync state, file provider behavior, and user
permissions. See [DISCLAIMER.md](DISCLAIMER.md).

## License

MIT License. See [LICENSE](LICENSE).

---

# CloudLocal Manager 中文说明

CloudLocal Manager 是一个轻量 macOS 工具，用于查看用户所选文件夹中的云端文件可用状态，并管理文件的本地副本。

它适合经常使用 iCloud Drive 存放大目录、需要快速判断哪些文件在本机、哪些仅在云端、哪些正在下载或上传的用户。

## 功能

- 扫描用户选择的文件夹。
- 显示文件可用状态。
- 下载选中的云端文件。
- 通过 macOS 系统接口移除选中文件的本地副本。
- 在 Finder 中显示选中文件。
- 默认只扫描当前层级，提高大目录性能。
- 可选择包含子文件夹。
- 可选择读取文件大小。
- 可停止正在进行的扫描。
- 支持 English 和中文界面切换。
- 不包含分析、遥测、广告 SDK 或远程日志。

## 为什么名称不使用 iCloud

CloudLocal Manager 可以用于用户主动选择的 iCloud Drive 文件夹，但它不是 Apple 产品。为了降低商标和误导关联风险，项目名称不把 Apple 商标作为产品主名。

Apple、macOS、Finder、iCloud、iCloud Drive 是 Apple Inc. 的商标。本项目与 Apple Inc. 无隶属、赞助、认可或认证关系。文中对 iCloud Drive 的引用仅用于描述兼容性。

## 系统要求

- macOS 13.0 或更高版本
- 默认构建目标为 Apple Silicon Mac
- Swift 命令行工具

当前脚本使用：

```zsh
-target arm64-apple-macosx13.0
```

## 构建

进入项目目录后运行：

```zsh
./build.sh
```

应用会生成在：

```text
dist/CloudLocal Manager.app
```

默认构建会做本机 ad-hoc App 封装，让 macOS 能识别这个 `.app` 包。这不使用 Apple Developer 证书、provisioning profile 或任何私有签名材料。

如果只是从源码运行，不需要生成可分发的 `.app` 包：

```zsh
./run.sh
```

直接生成到 Downloads：

```zsh
APP_PATH="$HOME/Downloads/CloudLocal Manager.app" ./build.sh
```

如果仓库位于云同步目录中，建议把成品构建到该目录之外，例如 Downloads。部分文件提供器可能会给 `.app` 包添加扩展属性，影响本机 App 校验。

如果要把可双击的二进制 App 分发给其他用户，请在仓库之外使用你自己的 Apple Developer 身份签名：

```zsh
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" ./build.sh
```

## 重新生成图标

图标由 Swift/AppKit 绘图代码生成，不依赖外部设计软件：

```zsh
./scripts/generate_iconset.sh
```

它会重新生成：

```text
Assets/CloudLocalManager-1024.png
Assets/CloudLocalManager.iconset/
Assets/CloudLocalManager.icns
```

## App Store 说明

`Entitlements-AppStore.plist` 是 Mac App Store 沙盒版本的起点：

```xml
com.apple.security.app-sandbox
com.apple.security.files.user-selected.read-write
```

正式上架前需要：

- 使用你自己的 reverse-DNS Bundle ID。
- 使用有效的 Apple Developer 发布证书。
- 充分测试沙盒环境下的文件夹选择、扫描、下载、移除本地副本和 Finder 显示。
- 如果作为付费 App 销售，需要完成付费 App 协议、税务和收款信息。
- 通过 Xcode Organizer、Transporter 或 App Store Connect 流程提交。

仓库不包含任何私有证书、provisioning profile 或 Apple 账号资料。

## 隐私

CloudLocal Manager 不收集、存储、传输、出售或分析任何个人数据。

应用只会读取用户通过 macOS 文件夹选择器主动选择的文件夹中的文件元数据。文件操作均通过 macOS 系统接口在本机执行。详见 [PRIVACY.md](PRIVACY.md)。

## 免责声明

CloudLocal Manager 按“现状”提供，不作任何保证。实际行为可能受到 macOS 版本、账号状态、同步状态、文件提供器行为和用户权限影响。详见 [DISCLAIMER.md](DISCLAIMER.md)。

## 许可证

MIT License。详见 [LICENSE](LICENSE)。
