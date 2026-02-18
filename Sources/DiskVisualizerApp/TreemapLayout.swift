import CoreGraphics
import Foundation

struct TreemapEntry: Identifiable {
    let id: String
    let item: DiskItem
    let rect: CGRect
}

enum TreemapLayout {
    static func entries(for items: [DiskItem], in rect: CGRect) -> [TreemapEntry] {
        let validItems = items.filter { $0.totalSize > 0 }
        guard !validItems.isEmpty, rect.width > 2, rect.height > 2 else {
            return []
        }

        let total = validItems.reduce(Int64(0)) { partial, item in
            partial + item.totalSize
        }

        guard total > 0 else {
            return []
        }

        var result: [TreemapEntry] = []
        result.reserveCapacity(validItems.count)

        let horizontal = rect.width >= rect.height
        var offset: CGFloat = horizontal ? rect.minX : rect.minY

        for (index, item) in validItems.enumerated() {
            let rectForItem: CGRect
            if index == validItems.count - 1 {
                if horizontal {
                    rectForItem = CGRect(
                        x: offset,
                        y: rect.minY,
                        width: max(0, rect.maxX - offset),
                        height: rect.height
                    )
                } else {
                    rectForItem = CGRect(
                        x: rect.minX,
                        y: offset,
                        width: rect.width,
                        height: max(0, rect.maxY - offset)
                    )
                }
            } else {
                let fraction = CGFloat(item.totalSize) / CGFloat(total)
                if horizontal {
                    let width = rect.width * fraction
                    rectForItem = CGRect(x: offset, y: rect.minY, width: width, height: rect.height)
                    offset += width
                } else {
                    let height = rect.height * fraction
                    rectForItem = CGRect(x: rect.minX, y: offset, width: rect.width, height: height)
                    offset += height
                }
            }

            if rectForItem.width < 1 || rectForItem.height < 1 {
                continue
            }

            result.append(TreemapEntry(id: item.id, item: item, rect: rectForItem.integral))
        }

        return result
    }
}
