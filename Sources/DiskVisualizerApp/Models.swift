import Foundation

struct DiskItem: Identifiable, Hashable {
    let id: String
    let url: URL
    let name: String
    let isDirectory: Bool
    let isPackage: Bool
    let ownSize: Int64
    let totalSize: Int64
    let children: [DiskItem]
    let isSynthetic: Bool

    init(
        url: URL,
        name: String,
        isDirectory: Bool,
        isPackage: Bool,
        ownSize: Int64,
        totalSize: Int64,
        children: [DiskItem],
        isSynthetic: Bool = false
    ) {
        self.id = isSynthetic ? "synthetic://\(name)-\(UUID().uuidString)" : url.path
        self.url = url
        self.name = name
        self.isDirectory = isDirectory
        self.isPackage = isPackage
        self.ownSize = max(0, ownSize)
        self.totalSize = max(0, totalSize)
        self.children = children
        self.isSynthetic = isSynthetic
    }

    var displayName: String {
        if name.isEmpty {
            return url.path.isEmpty ? "/" : url.path
        }
        return name
    }
}

struct ScanOptions {
    var includeHiddenFiles: Bool
    var includePackageContents: Bool
}

struct ScanProgress {
    let visitedItems: Int
    let currentPath: String
}

enum ItemKindFilter: String, CaseIterable {
    case both
    case files
    case directories

    var label: String {
        switch self {
        case .both:
            return "All"
        case .files:
            return "Files"
        case .directories:
            return "Folders"
        }
    }
}

enum ByteFormat {
    private static let formatter: ByteCountFormatter = {
        let formatter = ByteCountFormatter()
        formatter.countStyle = .file
        formatter.includesUnit = true
        formatter.includesCount = true
        formatter.isAdaptive = true
        return formatter
    }()

    static func string(_ bytes: Int64) -> String {
        formatter.string(fromByteCount: max(0, bytes))
    }
}
