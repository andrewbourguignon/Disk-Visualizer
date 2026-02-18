import AppKit
import Foundation

@MainActor
final class DiskVisualizerViewModel: ObservableObject {
    @Published private(set) var rootItem: DiskItem?
    @Published private(set) var focusItem: DiskItem?
    @Published var selectedItem: DiskItem?
    @Published var scannedURL: URL?

    @Published var isScanning = false
    @Published var statusMessage = "Select a folder to begin."

    @Published var includeHiddenFiles = false
    @Published var includePackageContents = false
    @Published var searchText = ""
    @Published var minimumSizeMB: Double = 0
    @Published var kindFilter: ItemKindFilter = .both

    private var activeScanToken = 0
    private let maxTreemapTiles = 1200
    private let maxListRows = 2000

    var focusTitle: String {
        focusItem?.displayName ?? ""
    }

    var minimumSizeBytes: Int64 {
        Int64(max(0, minimumSizeMB * 1_048_576))
    }

    var breadcrumb: [DiskItem] {
        guard let rootItem, let focusItem else {
            return []
        }

        var trail: [DiskItem] = []
        _ = findPath(targetID: focusItem.id, in: rootItem, trail: &trail)
        return trail
    }

    var treemapItems: [DiskItem] {
        let base = (focusItem?.children ?? []).filter(matchesFilter)
        if base.count > maxTreemapTiles {
            return Array(base.prefix(maxTreemapTiles))
        }
        return base
    }

    var hasTreemapTruncation: Bool {
        (focusItem?.children.filter(matchesFilter).count ?? 0) > maxTreemapTiles
    }

    var filteredDescendants: [DiskItem] {
        guard let focusItem else {
            return []
        }

        var all: [DiskItem] = []
        collectFilteredDescendants(of: focusItem, into: &all)
        all.sort { lhs, rhs in
            if lhs.totalSize == rhs.totalSize {
                return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
            }
            return lhs.totalSize > rhs.totalSize
        }

        if all.count > maxListRows {
            return Array(all.prefix(maxListRows))
        }
        return all
    }

    func chooseFolderAndScan() {
        let panel = NSOpenPanel()
        panel.title = "Choose Folder"
        panel.message = "Select a folder to visualize disk usage."
        panel.prompt = "Scan"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = false
        panel.directoryURL = scannedURL

        if panel.runModal() == .OK, let url = panel.url {
            startScan(url: url)
        }
    }

    func rescan() {
        guard let scannedURL else {
            chooseFolderAndScan()
            return
        }
        startScan(url: scannedURL)
    }

    func startScan(url: URL) {
        scannedURL = url
        selectedItem = nil
        isScanning = true
        statusMessage = "Scanning \(url.path)..."

        let options = ScanOptions(
            includeHiddenFiles: includeHiddenFiles,
            includePackageContents: includePackageContents
        )

        activeScanToken += 1
        let token = activeScanToken

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let scanner = FileSystemScanner()
            let result = scanner.scan(rootURL: url, options: options) { progress in
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.activeScanToken == token else {
                        return
                    }
                    self.statusMessage = "Scanning \(progress.visitedItems) items..."
                }
            }

            DispatchQueue.main.async { [weak self] in
                guard let self, self.activeScanToken == token else {
                    return
                }

                self.isScanning = false
                guard let result else {
                    self.rootItem = nil
                    self.focusItem = nil
                    self.statusMessage = "Scan failed. Check folder permissions and try again."
                    return
                }

                self.rootItem = result
                self.focusItem = result
                self.statusMessage = "Scan complete: \(ByteFormat.string(result.totalSize))"
            }
        }
    }

    func focus(on item: DiskItem) {
        guard item.isDirectory else {
            selectedItem = item
            return
        }

        guard let rootItem, contains(itemID: item.id, in: rootItem) else {
            return
        }

        focusItem = item
        selectedItem = item
    }

    func zoomOut() {
        guard let rootItem, let focusItem else {
            return
        }

        if focusItem.id == rootItem.id {
            return
        }

        if let parent = findParent(of: focusItem.id, in: rootItem) {
            self.focusItem = parent
            self.selectedItem = parent
        }
    }

    func select(item: DiskItem) {
        selectedItem = item
    }

    func revealInFinder(_ item: DiskItem?) {
        guard let item, !item.isSynthetic else {
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    func open(_ item: DiskItem?) {
        guard let item, !item.isSynthetic else {
            return
        }
        NSWorkspace.shared.open(item.url)
    }

    func copyPath(_ item: DiskItem?) {
        guard let item, !item.isSynthetic else {
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.url.path, forType: .string)
    }

    func percentOfFocus(_ item: DiskItem) -> Double {
        guard let focusItem, focusItem.totalSize > 0 else {
            return 0
        }
        return (Double(item.totalSize) / Double(focusItem.totalSize)) * 100
    }

    private func matchesFilter(_ item: DiskItem) -> Bool {
        if item.totalSize < minimumSizeBytes {
            return false
        }

        switch kindFilter {
        case .both:
            break
        case .files:
            if item.isDirectory {
                return false
            }
        case .directories:
            if !item.isDirectory {
                return false
            }
        }

        let term = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if term.isEmpty {
            return true
        }

        let haystack = "\(item.displayName) \(item.url.path)".lowercased()
        return haystack.contains(term.lowercased())
    }

    private func collectFilteredDescendants(of item: DiskItem, into result: inout [DiskItem]) {
        for child in item.children {
            if matchesFilter(child) {
                result.append(child)
            }
            if child.isDirectory {
                collectFilteredDescendants(of: child, into: &result)
            }
        }
    }

    private func contains(itemID: String, in node: DiskItem) -> Bool {
        if node.id == itemID {
            return true
        }
        for child in node.children where child.isDirectory {
            if contains(itemID: itemID, in: child) {
                return true
            }
        }
        return false
    }

    private func findPath(targetID: String, in node: DiskItem, trail: inout [DiskItem]) -> Bool {
        trail.append(node)
        if node.id == targetID {
            return true
        }

        for child in node.children where child.isDirectory {
            if findPath(targetID: targetID, in: child, trail: &trail) {
                return true
            }
        }

        _ = trail.popLast()
        return false
    }

    private func findParent(of itemID: String, in node: DiskItem) -> DiskItem? {
        for child in node.children where child.isDirectory {
            if child.id == itemID {
                return node
            }
            if let parent = findParent(of: itemID, in: child) {
                return parent
            }
        }
        return nil
    }
}
