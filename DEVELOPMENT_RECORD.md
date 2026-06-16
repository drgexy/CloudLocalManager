# CloudLocal Manager 开发记录与复现手册

记录日期：2026-06-16  
项目路径：`/Users/xinyu/Documents/随便/CloudLocalManagerSource`  
默认成品路径：`/Users/xinyu/Documents/随便/CloudLocalManagerSource/dist/CloudLocal Manager.app`

## 1. 项目背景

CloudLocal Manager 是一个独立开发的轻量 macOS 原生工具，用于查看和管理云同步文件夹中的本地副本状态。

最终应用名称统一为：

```text
CloudLocal Manager
```

当前功能：

- 选择一个 iCloud 文件夹
- 扫描文件和文件夹
- 显示 iCloud 状态：Local、Cloud only、Downloading、Uploading、Pending upload、Synced、Not iCloud、Unknown
- 默认只扫描当前层级，避免大目录卡顿
- 可选包含子文件夹
- 可选读取文件大小
- 下载选中文件
- 移除选中文件的本地副本
- 在 Finder 中显示选中文件
- 支持中文和 English 两种界面语言，通过界面右上角菜单切换
- 使用自制 macOS 图标

## 2. 当前开发环境

本机没有完整 Xcode，只有 Command Line Tools 和 Swift 编译器。

检查命令：

```zsh
swift --version
xcodebuild -version
security find-identity -v -p codesigning
```

本次记录时的环境：

```text
Apple Swift version 6.4
Target: arm64-apple-macosx27.0.0
```

`xcodebuild -version` 提示当前只有 Command Line Tools，不是完整 Xcode。  
开源仓库不包含任何私有签名证书、provisioning profile 或本机信任配置。`security find-identity -v -p codesigning` 的输出只代表当前电脑是否有可用 Apple Developer 签名身份；正式分发可双击二进制 App 时，应由分发者使用自己的 Apple Developer 证书签名和公证。

## 3. 目录结构

```text
CloudLocalManagerSource/
  AppStore/
    metadata-en.md
    metadata-zh.md
    release-checklist.md
  Assets/
    CloudLocalManager-1024.png
    CloudLocalManager.icns
    CloudLocalManager.iconset/
  Sources/
    CloudLocalManager.swift
  Tools/
    make_icon.swift
  Entitlements-AppStore.plist
  Info.plist
  build.sh
  run.sh
  README.md
  LICENSE
  NOTICE.md
  PRIVACY.md
  DISCLAIMER.md
  DEVELOPMENT_RECORD.md
```

主要文件说明：

- `Sources/CloudLocalManager.swift`：应用主体，SwiftUI + AppKit。
- `Tools/make_icon.swift`：用 macOS 原生绘图库生成 1024 PNG 图标。
- `Assets/CloudLocalManager.icns`：App 使用的 macOS 图标。
- `Info.plist`：App 包信息，包含名称、Bundle ID、图标、最低系统版本。
- `build.sh`：编译和打包脚本；默认使用本机 ad-hoc App 封装，不需要私有证书。
- `run.sh`：从源码直接编译并运行，适合开源用户本机验证。
- `Entitlements-AppStore.plist`：App Store 沙盒权限草案。
- `AppStore/`：上架文案、隐私说明和发布检查清单。

## 4. 源码设计

### 4.1 技术栈

- Swift 6.4
- SwiftUI：界面、表格、按钮、语言选择
- AppKit：选择文件夹、Finder 中显示文件
- Foundation FileManager：iCloud 文件状态、下载、本地副本移除

### 4.2 状态识别

文件状态由 `CloudState` 表示：

```swift
enum CloudState {
    case local
    case cloudOnly
    case downloading
    case uploading
    case waitingUpload
    case current
    case notCloud
    case unknown
}
```

状态识别读取这些资源键：

```swift
.isUbiquitousItemKey
.ubiquitousItemDownloadingStatusKey
.ubiquitousItemIsDownloadingKey
.ubiquitousItemIsUploadedKey
.ubiquitousItemIsUploadingKey
URLResourceKey("NSURLUbiquitousItemIsDownloadedKey")
```

其中 `NSURLUbiquitousItemIsDownloadedKey` 是关键补充。只看公开的 downloading status 时，一些仅云端或未同步项目会显示不准确。

判断顺序：

1. 非 iCloud 项目 -> `notCloud`
2. 正在上传 -> `uploading`
3. 未上传完成 -> `waitingUpload`
4. 正在下载 -> `downloading`
5. `NSURLUbiquitousItemIsDownloadedKey == false` -> `cloudOnly`
6. `ubiquitousItemDownloadingStatus == .current` -> `current`
7. `ubiquitousItemDownloadingStatus == .downloaded` -> `local`
8. `ubiquitousItemDownloadingStatus == .notDownloaded` -> `cloudOnly`
9. 其他 -> `unknown`

### 4.3 大目录性能优化

初版扫描慢的原因：

- 一次性深度遍历完整目录
- 每个文件都读取大小和 iCloud 状态
- 全部扫描完后才显示
- 最后整体排序

当前优化：

- 默认只扫描当前层级
- “Subfolders” 打开后才递归扫描
- “Sizes” 打开后才读取文件大小
- 分批返回扫描结果，每 150 个项目刷新一次 UI
- 提供 Stop 按钮取消扫描
- 不再对递归结果做全量排序

### 4.4 语言选择

界面语言由 `AppLanguage` 控制：

```swift
enum AppLanguage: String, CaseIterable, Identifiable {
    case zh
    case en
}
```

语言偏好使用：

```swift
@AppStorage("appLanguage")
```

这样应用重启后会保留用户选择。界面不是双语同时显示，而是通过右上角菜单选择中文或 English。

## 5. 图标设计与复现

图标要求：

- macOS 风格圆角方形
- 蓝绿色玻璃质感背景
- 中央白色云朵
- 文件层叠元素
- 同步完成的勾选符号
- 不使用文字或第三方标识

生成 1024 PNG：

```zsh
swift Tools/make_icon.swift /Users/xinyu/Documents/随便/CloudLocalManagerSource
```

生成 `.iconset` 和 `.icns`：

```zsh
ICONSET=/Users/xinyu/Documents/随便/CloudLocalManagerSource/Assets/CloudLocalManager.iconset
PNG=/Users/xinyu/Documents/随便/CloudLocalManagerSource/Assets/CloudLocalManager-1024.png

rm -rf "$ICONSET"
mkdir -p "$ICONSET"
sips -z 16 16 "$PNG" --out "$ICONSET/icon_16x16.png"
sips -z 32 32 "$PNG" --out "$ICONSET/icon_16x16@2x.png"
sips -z 32 32 "$PNG" --out "$ICONSET/icon_32x32.png"
sips -z 64 64 "$PNG" --out "$ICONSET/icon_32x32@2x.png"
sips -z 128 128 "$PNG" --out "$ICONSET/icon_128x128.png"
sips -z 256 256 "$PNG" --out "$ICONSET/icon_128x128@2x.png"
sips -z 256 256 "$PNG" --out "$ICONSET/icon_256x256.png"
sips -z 512 512 "$PNG" --out "$ICONSET/icon_256x256@2x.png"
sips -z 512 512 "$PNG" --out "$ICONSET/icon_512x512.png"
cp "$PNG" "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o /Users/xinyu/Documents/随便/CloudLocalManagerSource/Assets/CloudLocalManager.icns
```

## 6. 编译与本地打包

最简单构建：

```zsh
cd /Users/xinyu/Documents/随便/CloudLocalManagerSource
./build.sh
```

输出：

```text
/Users/xinyu/Documents/随便/CloudLocalManagerSource/dist/CloudLocal Manager.app
```

从源码直接运行，不生成可分发 `.app` 包：

```zsh
cd /Users/xinyu/Documents/随便/CloudLocalManagerSource
./run.sh
```

生成到 Downloads：

```zsh
APP_PATH="/Users/xinyu/Downloads/CloudLocal Manager.app" \
/Users/xinyu/Documents/随便/CloudLocalManagerSource/build.sh
```

如果源码目录位于 iCloud Drive 或其他文件提供器管理目录中，建议把最终 `.app` 输出到 Downloads 或其他非同步目录。同步目录可能给 `.app` 包添加 Finder/FileProvider 扩展属性，影响本机 App 校验。

`build.sh` 做了这些事：

1. 创建 `.app` 包结构
2. 复制 `Info.plist`
3. 复制 `CloudLocalManager.icns`
4. 使用 `swiftc` 编译 `Sources/CloudLocalManager.swift`
5. 清理扩展属性
6. 使用 `codesign -s -` 做本机 ad-hoc App 封装；如提供 `SIGN_IDENTITY`，改用该身份封装

当前核心编译命令：

```zsh
swiftc \
  -parse-as-library \
  -target arm64-apple-macosx13.0 \
  -O \
  "$ROOT/Sources/CloudLocalManager.swift" \
  -o "$MACOS/CloudLocalManager" \
  -framework SwiftUI \
  -framework AppKit
```

## 7. 验证步骤

### 7.1 类型检查

```zsh
swiftc -typecheck \
  -parse-as-library \
  -target arm64-apple-macosx13.0 \
  Sources/CloudLocalManager.swift \
  -framework SwiftUI \
  -framework AppKit
```

### 7.2 App 包检查

```zsh
test -x "/Users/xinyu/Documents/随便/CloudLocalManagerSource/dist/CloudLocal Manager.app/Contents/MacOS/CloudLocalManager"
```

默认开源构建不使用私有证书，但会做本机 ad-hoc App 封装，因此可以用 `codesign --verify` 检查包结构。需要正式分发可双击二进制时，由分发者使用自己的 Apple Developer 证书签名和公证。

### 7.3 App 信息

```zsh
plutil -p "/Users/xinyu/Documents/随便/CloudLocalManagerSource/dist/CloudLocal Manager.app/Contents/Info.plist"
```

关键字段：

```text
CFBundleDisplayName = CloudLocal Manager
CFBundleName = CloudLocal Manager
CFBundleExecutable = CloudLocalManager
CFBundleIdentifier = local.xinyu.CloudLocalManager
CFBundleIconFile = CloudLocalManager
LSMinimumSystemVersion = 13.0
```

### 7.4 启动

```zsh
open -n "/Users/xinyu/Documents/随便/CloudLocalManagerSource/dist/CloudLocal Manager.app"
pgrep -fl CloudLocalManager
```

说明：本机 ad-hoc App 封装不需要 Apple Developer 账号，也不包含任何私有证书。开源用户也可以用 `./run.sh` 从源码运行。

## 8. App Store 准备状态

已准备：

- 英文 App 名称：`CloudLocal Manager`
- 图标：`Assets/CloudLocalManager.icns`
- 中文/英文上架文案：`AppStore/metadata-zh.md`、`AppStore/metadata-en.md`
- 发布检查清单：`AppStore/release-checklist.md`
- 沙盒权限草案：`Entitlements-AppStore.plist`

当前不能直接发布到 Mac App Store 的原因：

- 本机没有完整 Xcode
- 仓库不包含 Apple Developer 签名证书，发布者需要使用自己的证书
- 当前 Bundle ID 是 `local.xinyu.CloudLocalManager`，正式上架前建议换成你自己域名下的 reverse-DNS ID，例如 `com.yourname.cloudlocalmanager`
- 付费上架还需要 App Store Connect 中接受 Paid Apps Agreement，并完成税务和收款信息

## 9. App Store 签名构建草案

有 Apple 证书后，可用同一个脚本传入签名身份和 entitlements：

```zsh
APP_PATH="/Users/xinyu/Downloads/CloudLocal Manager.app" \
SIGN_IDENTITY="3rd Party Mac Developer Application: Your Name (TEAMID)" \
ENTITLEMENTS="/Users/xinyu/Documents/随便/CloudLocalManagerSource/Entitlements-AppStore.plist" \
/Users/xinyu/Documents/随便/CloudLocalManagerSource/build.sh
```

注意：Mac App Store 通常还需要用 Xcode Organizer 或 Transporter 上传，并且要用正确的 Distribution / Installer 证书和 App Store Connect app record。仅本地自签名不能上架。

## 10. 当前文件校验值

记录时的 SHA-256：

```text
c9c8c0da7ea21f9272ea5cc380d387f69a85ff1b82d51d85e2b6eb9e94624c9b  Sources/CloudLocalManager.swift
a636870864c0f322f55b496e1c0d91efe9cd75516a896249fec470c773e77dd6  build.sh
ed4502bebcb2612294d1fcc1ae1b32b2b393db529472d08639384da2a773ddb8  run.sh
62b99408b80541953739b8729a1f0da869376ed1d1f761e6c16dcd789bef23d0  Assets/CloudLocalManager.icns
3550d7528b2b1ff3f06eb458e26ca1cf488fceef2dbdfd01a8de968ff30224da  README.md
9dfd02e962822914655282eae73a4b4e4b969f9d404e99acd69af76c4a360a7f  LICENSE
868162f44a9756e8d193c7989d4bff46237b5dbf16a2723d25e13645ac550c35  NOTICE.md
3a9be328e5c8ecc9aa2d7f64cec3333791e1fff8955543a22335b21d6b99b13a  PRIVACY.md
5944045b7e101b39378db17600595dba5ffe47aad6077a3ac0553ce8be77384a  DISCLAIMER.md
```

如果继续修改源码，这些值会变化。

## 11. 复现流程摘要

从干净源码目录重新生成 App：

```zsh
cd /Users/xinyu/Documents/随便/CloudLocalManagerSource

swift Tools/make_app_icon.swift "$PWD"

ICONSET="$PWD/Assets/CloudLocalManager.iconset"
PNG="$PWD/Assets/CloudLocalManager-1024.png"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
sips -z 16 16 "$PNG" --out "$ICONSET/icon_16x16.png"
sips -z 32 32 "$PNG" --out "$ICONSET/icon_16x16@2x.png"
sips -z 32 32 "$PNG" --out "$ICONSET/icon_32x32.png"
sips -z 64 64 "$PNG" --out "$ICONSET/icon_32x32@2x.png"
sips -z 128 128 "$PNG" --out "$ICONSET/icon_128x128.png"
sips -z 256 256 "$PNG" --out "$ICONSET/icon_128x128@2x.png"
sips -z 256 256 "$PNG" --out "$ICONSET/icon_256x256.png"
sips -z 512 512 "$PNG" --out "$ICONSET/icon_256x256@2x.png"
sips -z 512 512 "$PNG" --out "$ICONSET/icon_512x512.png"
cp "$PNG" "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o "$PWD/Assets/CloudLocalManager.icns"

./build.sh
./run.sh
```
