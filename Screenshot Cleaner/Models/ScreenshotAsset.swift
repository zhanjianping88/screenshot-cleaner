import Foundation
import Photos

struct ScreenshotAsset: Identifiable, Hashable {
    let asset: PHAsset
    var sizeInBytes: Int64?

    var id: String {
        asset.localIdentifier
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: ScreenshotAsset, rhs: ScreenshotAsset) -> Bool {
        lhs.id == rhs.id
    }
}

struct CleanupResult {
    let deletedCount: Int
    let freedBytes: Int64
}

enum ReviewDecision {
    case delete
    case keep
}
