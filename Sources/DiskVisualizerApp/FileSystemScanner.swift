import Foundation

final class FileSystemScanner {
    private let fileManager = FileManager.default
    private let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey,
        .isRegularFileKey,
        .isSymbolicLinkKey,
        .isHiddenKey,
        .isPackageKey,
        .nameKey,
        .fileSizeKey,
        .fileAllocatedSizeKey,
        .totalFileAllocatedSizeKey
    ]

    private var visitedCount = 0

    func scan(rootURL: URL, options: ScanOptions, progress: (ScanProgress) -> Void) -> DiskItem? {
        visitedCount = 0
        return scanNode(url: rootURL, rootURL: rootURL, options: options, progress: progress)
    }

    private func scanNode(
        url: URL,
        rootURL: URL,
        options: ScanOptions,
        progress: (ScanProgress) -> Void
    ) -> DiskItem? {
        let values: URLResourceValues
        do {
            values = try url.resourceValues(forKeys: resourceKeys)
        } catch {
            return nil
        }

        if values.isSymbolicLink == true {
            return nil
        }

        if url != rootURL, values.isHidden == true, !options.includeHiddenFiles {
            return nil
        }

        visitedCount += 1
        if visitedCount % 200 == 0 {
            progress(ScanProgress(visitedItems: visitedCount, currentPath: url.path))
        }

        let itemName = values.name ?? url.lastPathComponent
        let isDirectory = values.isDirectory == true
        let isPackage = values.isPackage == true

        if isDirectory {
            if isPackage, !options.includePackageContents, url != rootURL {
                let opaqueSize = packageSize(url: url, options: options, progress: progress)
                return DiskItem(
                    url: url,
                    name: itemName,
                    isDirectory: false,
                    isPackage: true,
                    ownSize: opaqueSize,
                    totalSize: opaqueSize,
                    children: []
                )
            }

            let childURLs: [URL]
            do {
                var readOptions: FileManager.DirectoryEnumerationOptions = []
                if !options.includeHiddenFiles {
                    readOptions.insert(.skipsHiddenFiles)
                }
                childURLs = try fileManager.contentsOfDirectory(
                    at: url,
                    includingPropertiesForKeys: Array(resourceKeys),
                    options: readOptions
                )
            } catch {
                return DiskItem(
                    url: url,
                    name: itemName,
                    isDirectory: true,
                    isPackage: isPackage,
                    ownSize: 0,
                    totalSize: 0,
                    children: []
                )
            }

            var children: [DiskItem] = []
            children.reserveCapacity(childURLs.count)

            var totalSize: Int64 = 0
            for childURL in childURLs {
                guard let child = scanNode(
                    url: childURL,
                    rootURL: rootURL,
                    options: options,
                    progress: progress
                ) else {
                    continue
                }

                children.append(child)
                totalSize += child.totalSize
            }

            children.sort { lhs, rhs in
                if lhs.totalSize == rhs.totalSize {
                    return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
                }
                return lhs.totalSize > rhs.totalSize
            }

            let ownSize = Int64(values.fileAllocatedSize ?? values.totalFileAllocatedSize ?? values.fileSize ?? 0)
            let combined = max(totalSize, ownSize)
            return DiskItem(
                url: url,
                name: itemName,
                isDirectory: true,
                isPackage: isPackage,
                ownSize: ownSize,
                totalSize: combined,
                children: children
            )
        }

        let fileSize = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
        return DiskItem(
            url: url,
            name: itemName,
            isDirectory: false,
            isPackage: isPackage,
            ownSize: fileSize,
            totalSize: fileSize,
            children: []
        )
    }

    private func packageSize(url: URL, options: ScanOptions, progress: (ScanProgress) -> Void) -> Int64 {
        var total: Int64 = 0
        var enumOptions: FileManager.DirectoryEnumerationOptions = []
        if !options.includeHiddenFiles {
            enumOptions.insert(.skipsHiddenFiles)
        }

        guard let enumerator = fileManager.enumerator(
            at: url,
            includingPropertiesForKeys: Array(resourceKeys),
            options: enumOptions
        ) else {
            return 0
        }

        while let fileURL = enumerator.nextObject() as? URL {
            let values: URLResourceValues
            do {
                values = try fileURL.resourceValues(forKeys: resourceKeys)
            } catch {
                continue
            }

            if values.isSymbolicLink == true || values.isDirectory == true {
                continue
            }

            let size = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
            total += max(0, size)

            visitedCount += 1
            if visitedCount % 500 == 0 {
                progress(ScanProgress(visitedItems: visitedCount, currentPath: fileURL.path))
            }
        }

        return total
    }
}
