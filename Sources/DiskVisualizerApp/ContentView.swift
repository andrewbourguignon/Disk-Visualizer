import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel = DiskVisualizerViewModel()

    var body: some View {
        VStack(spacing: 0) {
            controlsBar
            Divider()

            if viewModel.rootItem == nil {
                emptyState
            } else {
                HSplitView {
                    treemapPanel
                    inspectorPanel
                        .frame(minWidth: 320, idealWidth: 360, maxWidth: 460)
                }
            }

            Divider()
            statusBar
        }
        .frame(minWidth: 1160, minHeight: 760)
    }

    private var controlsBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Button("Choose Folder") {
                    viewModel.chooseFolderAndScan()
                }
                .keyboardShortcut("o", modifiers: [.command])

                Button("Rescan") {
                    viewModel.rescan()
                }
                .disabled(viewModel.scannedURL == nil || viewModel.isScanning)

                Button("Zoom Out") {
                    viewModel.zoomOut()
                }
                .disabled(viewModel.breadcrumb.count <= 1)

                Divider()
                    .frame(height: 18)

                Picker("Kind", selection: $viewModel.kindFilter) {
                    ForEach(ItemKindFilter.allCases, id: \.self) { kind in
                        Text(kind.label).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 220)

                HStack(spacing: 6) {
                    Text("Min")
                    TextField(
                        "MB",
                        value: $viewModel.minimumSizeMB,
                        format: .number.precision(.fractionLength(0...1))
                    )
                    .frame(width: 76)
                    .textFieldStyle(.roundedBorder)
                    Text("MB")
                }

                Toggle("Hidden", isOn: $viewModel.includeHiddenFiles)
                    .toggleStyle(.switch)
                Toggle("Packages", isOn: $viewModel.includePackageContents)
                    .toggleStyle(.switch)
                    .help("If disabled, package folders are counted as single file-like items.")

                Spacer(minLength: 4)
            }

            HStack(spacing: 10) {
                TextField("Filter by name or path", text: $viewModel.searchText)
                    .textFieldStyle(.roundedBorder)

                if viewModel.isScanning {
                    ProgressView()
                        .controlSize(.small)
                }
            }
        }
        .padding(10)
    }

    private var treemapPanel: some View {
        VStack(spacing: 0) {
            breadcrumbBar
            Divider()

            GeometryReader { proxy in
                let rect = CGRect(origin: .zero, size: proxy.size)
                let entries = TreemapLayout.entries(for: viewModel.treemapItems, in: rect)

                ZStack(alignment: .topLeading) {
                    Color(nsColor: .textBackgroundColor)

                    ForEach(entries) { entry in
                        TreemapTile(
                            entry: entry,
                            isSelected: viewModel.selectedItem?.id == entry.item.id,
                            parentSize: viewModel.focusItem?.totalSize ?? 0,
                            onSelect: {
                                viewModel.select(item: entry.item)
                            },
                            onZoom: {
                                viewModel.focus(on: entry.item)
                            },
                            onReveal: {
                                viewModel.revealInFinder(entry.item)
                            },
                            onOpen: {
                                viewModel.open(entry.item)
                            },
                            onCopyPath: {
                                viewModel.copyPath(entry.item)
                            }
                        )
                    }

                    if entries.isEmpty {
                        VStack(spacing: 8) {
                            Image(systemName: "line.3.horizontal.decrease.circle")
                                .font(.system(size: 30, weight: .regular))
                                .foregroundStyle(.secondary)
                            Text("No Matching Items")
                                .font(.headline)
                            Text("Adjust filters or lower the minimum size.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }

            if viewModel.hasTreemapTruncation {
                HStack {
                    Text("Treemap shows the largest \(viewModel.treemapItems.count) children to keep rendering smooth.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(nsColor: .controlBackgroundColor))
            }
        }
    }

    private var breadcrumbBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(viewModel.breadcrumb.enumerated()), id: \.element.id) { index, item in
                    Button(item.displayName) {
                        viewModel.focus(on: item)
                    }
                    .buttonStyle(.link)

                    if index < viewModel.breadcrumb.count - 1 {
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
    }

    private var inspectorPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            GroupBox("Selected Item") {
                VStack(alignment: .leading, spacing: 8) {
                    if let selected = viewModel.selectedItem {
                        LabeledContent("Name", value: selected.displayName)
                        LabeledContent("Path", value: selected.url.path)
                            .lineLimit(2)
                        LabeledContent("Kind", value: selected.isDirectory ? "Folder" : "File")
                        LabeledContent("Size", value: ByteFormat.string(selected.totalSize))
                        LabeledContent("Share", value: String(format: "%.2f%% of current view", viewModel.percentOfFocus(selected)))

                        HStack(spacing: 8) {
                            Button("Reveal") {
                                viewModel.revealInFinder(selected)
                            }
                            Button("Open") {
                                viewModel.open(selected)
                            }
                            Button("Copy Path") {
                                viewModel.copyPath(selected)
                            }

                            if selected.isDirectory {
                                Button("Zoom In") {
                                    viewModel.focus(on: selected)
                                }
                            }
                        }
                    } else {
                        Text("Select an item in the treemap or list.")
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            GroupBox("Filtered Items") {
                List(viewModel.filteredDescendants, id: \.id) { item in
                    HStack(spacing: 8) {
                        Image(systemName: item.isDirectory ? "folder.fill" : "doc.fill")
                            .foregroundStyle(item.isDirectory ? .yellow : .secondary)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayName)
                                .lineLimit(1)
                            Text(item.url.path)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer()

                        Text(ByteFormat.string(item.totalSize))
                            .font(.caption.monospacedDigit())
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        viewModel.select(item: item)
                    }
                    .onTapGesture(count: 2) {
                        if item.isDirectory {
                            viewModel.focus(on: item)
                        }
                    }
                    .contextMenu {
                        Button("Reveal in Finder") {
                            viewModel.revealInFinder(item)
                        }
                        Button("Open") {
                            viewModel.open(item)
                        }
                        Button("Copy Path") {
                            viewModel.copyPath(item)
                        }
                        if item.isDirectory {
                            Button("Zoom In") {
                                viewModel.focus(on: item)
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .padding(10)
    }

    private var statusBar: some View {
        HStack(spacing: 8) {
            Text(viewModel.statusMessage)
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()

            if let focused = viewModel.focusItem {
                Text("Current View: \(ByteFormat.string(focused.totalSize))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "internaldrive")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(.secondary)
            Text("Scan a folder to start")
                .font(.title3)
            Text("Choose any directory on your Mac to map file sizes, filter results, and reveal items in Finder.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(maxWidth: 480)
            Button("Choose Folder") {
                viewModel.chooseFolderAndScan()
            }
            .keyboardShortcut(.defaultAction)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
    }
}

private struct TreemapTile: View {
    let entry: TreemapEntry
    let isSelected: Bool
    let parentSize: Int64
    let onSelect: () -> Void
    let onZoom: () -> Void
    let onReveal: () -> Void
    let onOpen: () -> Void
    let onCopyPath: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(tileGradient)

            if entry.rect.width > 80, entry.rect.height > 34 {
                VStack(alignment: .leading, spacing: 2) {
                    Text(entry.item.displayName)
                        .font(.caption.bold())
                        .lineLimit(1)
                    Text(ByteFormat.string(entry.item.totalSize))
                        .font(.caption2)
                        .lineLimit(1)
                    if parentSize > 0 {
                        Text(String(format: "%.1f%%", (Double(entry.item.totalSize) / Double(parentSize)) * 100))
                            .font(.caption2)
                            .lineLimit(1)
                    }
                }
                .foregroundStyle(labelColor)
                .padding(5)
            }
        }
        .frame(width: entry.rect.width, height: entry.rect.height)
        .position(x: entry.rect.midX, y: entry.rect.midY)
        .overlay {
            Rectangle()
                .stroke(isSelected ? Color.white : Color.black.opacity(0.28), lineWidth: isSelected ? 2 : 1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            onSelect()
        }
        .onTapGesture(count: 2) {
            if entry.item.isDirectory {
                onZoom()
            }
        }
        .contextMenu {
            Button("Reveal in Finder") {
                onReveal()
            }
            Button("Open") {
                onOpen()
            }
            Button("Copy Path") {
                onCopyPath()
            }
            if entry.item.isDirectory {
                Button("Zoom In") {
                    onZoom()
                }
            }
        }
    }

    private var tileGradient: LinearGradient {
        let key = colorKey
        let raw = Double(stableHash(key) % 10_000) / 10_000.0
        let hue = entry.item.isDirectory ? (0.05 + raw * 0.45) : (0.55 + raw * 0.40)

        // Emphasize relative size with stronger saturation/brightness on larger tiles.
        let weight = sizeWeight
        let saturation = min(1.0, (entry.item.isDirectory ? 0.38 : 0.52) + (0.43 * weight))
        let light = min(1.0, 0.44 + (0.42 * weight))
        let dark = max(0.18, light - 0.16)

        return LinearGradient(
            colors: [
                Color(hue: hue, saturation: saturation, brightness: light),
                Color(hue: hue, saturation: saturation, brightness: dark)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var labelColor: Color {
        sizeWeight > 0.85 ? Color.black.opacity(0.8) : .white
    }

    private var colorKey: String {
        if entry.item.isDirectory {
            return entry.item.displayName.lowercased()
        }
        return entry.item.url.pathExtension.isEmpty
            ? entry.item.displayName.lowercased()
            : entry.item.url.pathExtension.lowercased()
    }

    private var sizeWeight: Double {
        guard parentSize > 0 else {
            return 0.5
        }
        let fraction = Double(entry.item.totalSize) / Double(parentSize)
        return min(1, max(0, pow(fraction, 0.33)))
    }

    private func stableHash(_ string: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in string.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return hash
    }
}
