import SwiftUI
import AppKit

enum AppLanguage: String, CaseIterable, Identifiable {
    case zh
    case en

    var id: String { rawValue }

    var menuTitle: String {
        switch self {
        case .zh: return "中文"
        case .en: return "English"
        }
    }
}

enum CloudState: Sendable {
    case local
    case cloudOnly
    case downloading
    case uploading
    case waitingUpload
    case current
    case notCloud
    case unknown

    func title(_ language: AppLanguage) -> String {
        switch (self, language) {
        case (.local, .zh): return "已在本机"
        case (.local, .en): return "Local"
        case (.cloudOnly, .zh): return "仅在云端"
        case (.cloudOnly, .en): return "Cloud only"
        case (.downloading, .zh): return "下载中"
        case (.downloading, .en): return "Downloading"
        case (.uploading, .zh): return "上传中"
        case (.uploading, .en): return "Uploading"
        case (.waitingUpload, .zh): return "待上传"
        case (.waitingUpload, .en): return "Pending upload"
        case (.current, .zh): return "已同步"
        case (.current, .en): return "Synced"
        case (.notCloud, .zh): return "非 iCloud"
        case (.notCloud, .en): return "Not iCloud"
        case (.unknown, .zh): return "未知"
        case (.unknown, .en): return "Unknown"
        }
    }
}

enum FileActionKind {
    case download
    case evict

    func title(_ language: AppLanguage) -> String {
        switch (self, language) {
        case (.download, .zh): return "下载"
        case (.download, .en): return "Download"
        case (.evict, .zh): return "移除本地副本"
        case (.evict, .en): return "Remove local copy"
        }
    }
}

enum StatusMessage {
    case chooseFolder
    case scanning
    case scanningFound(Int)
    case scanned(Int)
    case stopped(Int)
    case selectFilesFirst
    case running(FileActionKind)
    case commandSent(FileActionKind)
    case actionDoneWithFailures(FileActionKind, Int)

    func text(_ language: AppLanguage) -> String {
        switch (self, language) {
        case (.chooseFolder, .zh): return "请选择一个文件夹"
        case (.chooseFolder, .en): return "Choose a folder"
        case (.scanning, .zh): return "正在扫描..."
        case (.scanning, .en): return "Scanning..."
        case let (.scanningFound(count), .zh): return "正在扫描...已发现 \(count) 个项目"
        case let (.scanningFound(count), .en): return "Scanning... \(count) items found"
        case let (.scanned(count), .zh): return "已扫描 \(count) 个项目"
        case let (.scanned(count), .en): return "Scanned \(count) items"
        case let (.stopped(count), .zh): return "已停止，当前显示 \(count) 个项目"
        case let (.stopped(count), .en): return "Stopped, showing \(count) items"
        case (.selectFilesFirst, .zh): return "请先选择文件"
        case (.selectFilesFirst, .en): return "Select files first"
        case let (.running(action), .zh): return "正在执行：\(action.title(.zh))..."
        case let (.running(action), .en): return "Running: \(action.title(.en))..."
        case let (.commandSent(action), .zh): return "\(action.title(.zh))命令已发送"
        case let (.commandSent(action), .en): return "\(action.title(.en)) command sent"
        case let (.actionDoneWithFailures(action, count), .zh): return "\(action.title(.zh))完成，\(count) 个项目失败"
        case let (.actionDoneWithFailures(action, count), .en): return "\(action.title(.en)) done, \(count) failed"
        }
    }
}

struct CloudItem: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let relativePath: String
    let isDirectory: Bool
    let sizeText: String
    let state: CloudState

    var id: String { url.path }
}

struct ScanBatch: Sendable {
    let items: [CloudItem]
    let scannedCount: Int
}

@MainActor
final class CloudScanner: ObservableObject {
    @Published var rootURL: URL?
    @Published var items: [CloudItem] = []
    @Published var selectedIDs = Set<CloudItem.ID>()
    @Published var isScanning = false
    @Published var includeSubfolders = false
    @Published var includeFileSizes = false
    @Published var status: StatusMessage = .chooseFolder
    private var scanTask: Task<Void, Never>?
    private var scanGeneration = 0

    var selectedItems: [CloudItem] {
        items.filter { selectedIDs.contains($0.id) }
    }

    func chooseFolder(title: String = "Choose a folder") {
        let panel = NSOpenPanel()
        panel.title = title
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = FileManager.default.url(forUbiquityContainerIdentifier: nil)?
            .deletingLastPathComponent()
            .deletingLastPathComponent()

        if panel.runModal() == .OK, let url = panel.url {
            rootURL = url
            scan()
        }
    }

    func scan() {
        guard let rootURL else {
            chooseFolder()
            return
        }

        scanTask?.cancel()
        scanGeneration += 1
        let generation = scanGeneration
        isScanning = true
        status = .scanning
        items = []
        selectedIDs = []

        let recursive = includeSubfolders
        let withSizes = includeFileSizes
        scanTask = Task {
            let stream = Self.scanItems(rootURL: rootURL, recursive: recursive, includeFileSizes: withSizes)
            for await batch in stream {
                if Task.isCancelled || generation != scanGeneration { return }
                items.append(contentsOf: batch.items)
                status = .scanningFound(batch.scannedCount)
            }
            if !Task.isCancelled && generation == scanGeneration {
                isScanning = false
                status = .scanned(items.count)
            }
        }
    }

    func stopScan() {
        scanTask?.cancel()
        scanGeneration += 1
        scanTask = nil
        isScanning = false
        status = .stopped(items.count)
    }

    func downloadSelected() {
        runFileAction(kind: .download) { url in
            try FileManager.default.startDownloadingUbiquitousItem(at: url)
        }
    }

    func evictSelected() {
        runFileAction(kind: .evict) { url in
            try FileManager.default.evictUbiquitousItem(at: url)
        }
    }

    func revealSelected() {
        guard let first = selectedItems.first else { return }
        NSWorkspace.shared.activateFileViewerSelecting([first.url])
    }

    private func runFileAction(kind: FileActionKind, action: @escaping (URL) throws -> Void) {
        let targets = selectedItems
        guard !targets.isEmpty else {
            status = .selectFilesFirst
            return
        }

        status = .running(kind)
        Task.detached(priority: .userInitiated) {
            var failures = 0
            for item in targets {
                do {
                    try action(item.url)
                } catch {
                    failures += 1
                }
            }
            let failureCount = failures

            await MainActor.run {
                self.status = failureCount == 0 ? .commandSent(kind) : .actionDoneWithFailures(kind, failureCount)
                self.scan()
            }
        }
    }

    nonisolated private static func scanItems(rootURL: URL, recursive: Bool, includeFileSizes: Bool) -> AsyncStream<ScanBatch> {
        AsyncStream { continuation in
            let task = Task.detached(priority: .userInitiated) {
                var batch: [CloudItem] = []
                var scannedCount = 0
                let batchSize = 250
                var lastEmit = Date()

                func emitIfNeeded(force: Bool = false) {
                    let shouldEmitByTime = Date().timeIntervalSince(lastEmit) > 0.18
                    guard force || batch.count >= batchSize || shouldEmitByTime else { return }
                    guard !batch.isEmpty else { return }
                    let outgoing = batch
                    batch.removeAll(keepingCapacity: true)
                    lastEmit = Date()
                    continuation.yield(ScanBatch(items: outgoing, scannedCount: scannedCount))
                }

                let urls = makeURLSequence(rootURL: rootURL, recursive: recursive)
                for url in urls {
                    if Task.isCancelled { break }
                    if let item = makeItem(url: url, rootURL: rootURL, includeFileSizes: includeFileSizes) {
                        batch.append(item)
                        scannedCount += 1
                        emitIfNeeded()
                    }
                }

                emitIfNeeded(force: true)
                continuation.finish()
            }
            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }

    nonisolated private static func makeURLSequence(rootURL: URL, recursive: Bool) -> AnySequence<URL> {
        if !recursive {
            let keys: [URLResourceKey] = [.nameKey, .isDirectoryKey]
            let urls = (try? FileManager.default.contentsOfDirectory(
                at: rootURL,
                includingPropertiesForKeys: keys,
                options: [.skipsHiddenFiles]
            )) ?? []
            let sortedURLs = urls.sorted { lhs, rhs in
                lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent) == .orderedAscending
            }
            return AnySequence(sortedURLs)
        }

        let keys: [URLResourceKey] = [.nameKey, .isDirectoryKey]
        let options: FileManager.DirectoryEnumerationOptions = [
            .skipsHiddenFiles,
            .skipsPackageDescendants
        ]
        let enumerator = FileManager.default.enumerator(
            at: rootURL,
            includingPropertiesForKeys: keys,
            options: options
        )
        return AnySequence {
            AnyIterator {
                enumerator?.nextObject() as? URL
            }
        }
    }

    nonisolated private static func makeItem(url: URL, rootURL: URL, includeFileSizes: Bool) -> CloudItem? {
        let keys: [URLResourceKey] = [
            .nameKey,
            .isDirectoryKey,
            .isUbiquitousItemKey,
            .ubiquitousItemDownloadingStatusKey,
            .ubiquitousItemIsDownloadingKey,
            .ubiquitousItemIsUploadedKey,
            .ubiquitousItemIsUploadingKey,
            URLResourceKey("NSURLUbiquitousItemIsDownloadedKey")
        ]
        var requestedKeys = keys
        if includeFileSizes {
            requestedKeys.append(.fileSizeKey)
            requestedKeys.append(.totalFileAllocatedSizeKey)
        }

        guard let values = try? url.resourceValues(forKeys: Set(requestedKeys)) else { return nil }
        let name = values.name ?? url.lastPathComponent
        let relativePath = url.path.replacingOccurrences(of: rootURL.path + "/", with: "")
        let isDirectory = values.isDirectory ?? false
        let size = values.fileSize ?? values.totalFileAllocatedSize ?? 0
        let sizeText = isDirectory || !includeFileSizes ? "-" : ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        let state = state(from: values)

        return CloudItem(
            url: url,
            name: name,
            relativePath: relativePath,
            isDirectory: isDirectory,
            sizeText: sizeText,
            state: state
        )
    }

    nonisolated private static func state(from values: URLResourceValues) -> CloudState {
        guard values.isUbiquitousItem == true else { return .notCloud }
        if values.ubiquitousItemIsUploading == true { return .uploading }
        if values.ubiquitousItemIsUploaded == false { return .waitingUpload }
        if values.ubiquitousItemIsDownloading == true { return .downloading }

        if let isDownloaded = values.allValues[URLResourceKey("NSURLUbiquitousItemIsDownloadedKey")] as? Bool,
           !isDownloaded {
            return .cloudOnly
        }

        switch values.ubiquitousItemDownloadingStatus {
        case .current:
            return .current
        case .downloaded:
            return .local
        case .notDownloaded:
            return .cloudOnly
        default:
            return .unknown
        }
    }
}

struct ContentView: View {
    @StateObject private var scanner = CloudScanner()
    @AppStorage("appLanguage") private var languageRawValue = AppLanguage.zh.rawValue

    private var language: AppLanguage {
        get { AppLanguage(rawValue: languageRawValue) ?? .zh }
        nonmutating set { languageRawValue = newValue.rawValue }
    }

    var body: some View {
        VStack(spacing: 0) {
            toolbar
            Divider()
            table
            Divider()
            footer
        }
        .frame(minWidth: 920, minHeight: 560)
    }

    private var toolbar: some View {
        HStack(spacing: 10) {
            Button {
                scanner.chooseFolder(title: text(zh: "选择要管理的文件夹", en: "Choose a folder"))
            } label: {
                Label(text(zh: "选择", en: "Choose"), systemImage: "folder")
            }

            Button {
                scanner.scan()
            } label: {
                Label(text(zh: "扫描", en: "Scan"), systemImage: "arrow.clockwise")
            }
            .disabled(scanner.isScanning)

            Button {
                scanner.stopScan()
            } label: {
                Label(text(zh: "停止", en: "Stop"), systemImage: "stop")
            }
            .disabled(!scanner.isScanning)

            Divider()
                .frame(height: 22)

            Toggle(text(zh: "包含子文件夹", en: "Subfolders"), isOn: $scanner.includeSubfolders)
                .toggleStyle(.checkbox)
                .disabled(scanner.isScanning)

            Toggle(text(zh: "读取大小", en: "Sizes"), isOn: $scanner.includeFileSizes)
                .toggleStyle(.checkbox)
                .disabled(scanner.isScanning)

            Divider()
                .frame(height: 22)

            Button {
                scanner.downloadSelected()
            } label: {
                Label(text(zh: "下载", en: "Download"), systemImage: "icloud.and.arrow.down")
            }
            .disabled(scanner.selectedItems.isEmpty)

            Button(role: .destructive) {
                scanner.evictSelected()
            } label: {
                Label(text(zh: "移除本地副本", en: "Remove local copy"), systemImage: "icloud.slash")
            }
            .disabled(scanner.selectedItems.isEmpty)

            Button {
                scanner.revealSelected()
            } label: {
                Label(text(zh: "显示", en: "Reveal"), systemImage: "finder")
            }
            .disabled(scanner.selectedItems.isEmpty)

            Spacer()

            if scanner.isScanning {
                ProgressView()
                    .controlSize(.small)
            }

            Picker(text(zh: "语言", en: "Language"), selection: Binding(
                get: { language },
                set: { language = $0 }
            )) {
                ForEach(AppLanguage.allCases) { option in
                    Text(option.menuTitle).tag(option)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 132)
        }
        .padding(12)
    }

    private var table: some View {
        Table(scanner.items, selection: $scanner.selectedIDs) {
            TableColumn(text(zh: "名称", en: "Name")) { item in
                HStack {
                    Image(systemName: item.isDirectory ? "folder" : iconName(for: item.state))
                        .foregroundStyle(color(for: item.state))
                    Text(item.name)
                        .lineLimit(1)
                }
            }
            .width(min: 180, ideal: 260)

            TableColumn(text(zh: "状态", en: "Status")) { item in
                Text(item.state.title(language))
                    .foregroundStyle(color(for: item.state))
            }
            .width(130)

            TableColumn(text(zh: "大小", en: "Size"), value: \.sizeText)
                .width(100)

            TableColumn(text(zh: "路径", en: "Path"), value: \.relativePath)
                .width(min: 260, ideal: 520)
        }
    }

    private var footer: some View {
        HStack {
            Text(scanner.status.text(language))
            Spacer()
            if let root = scanner.rootURL {
                Text(root.path)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func text(zh: String, en: String) -> String {
        language == .zh ? zh : en
    }

    private func iconName(for state: CloudState) -> String {
        switch state {
        case .cloudOnly: return "icloud"
        case .downloading: return "arrow.down.circle"
        case .uploading: return "arrow.up.circle"
        case .waitingUpload: return "exclamationmark.icloud"
        case .current, .local: return "checkmark.circle"
        case .notCloud: return "doc"
        case .unknown: return "questionmark.circle"
        }
    }

    private func color(for state: CloudState) -> Color {
        switch state {
        case .cloudOnly: return .blue
        case .downloading, .uploading: return .orange
        case .waitingUpload: return .red
        case .current, .local: return .green
        case .notCloud: return .secondary
        case .unknown: return .gray
        }
    }
}

@main
final class CloudLocalManagerApplication: NSObject, NSApplicationDelegate {
    private static var retainedDelegate: CloudLocalManagerApplication?
    private var window: NSWindow?

    static func main() {
        let app = NSApplication.shared
        let delegate = CloudLocalManagerApplication()
        retainedDelegate = delegate
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        showMainWindow()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            showMainWindow()
        }
        return true
    }

    private func showMainWindow() {
        if let window {
            window.makeKeyAndOrderFront(nil)
            return
        }

        let contentView = ContentView()
        let hostingController = NSHostingController(rootView: contentView)
        let newWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 980, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        newWindow.title = "CloudLocal Manager"
        newWindow.contentViewController = hostingController
        newWindow.center()
        newWindow.makeKeyAndOrderFront(nil)
        window = newWindow
    }
}
