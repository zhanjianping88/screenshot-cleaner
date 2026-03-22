import Combine
import Foundation
import Photos

@MainActor
final class SwipeReviewViewModel: ObservableObject {
    @Published private(set) var assets: [ScreenshotAsset]
    @Published private(set) var currentIndex = 0
    @Published private(set) var deleteCandidates: [ScreenshotAsset] = []
    @Published private(set) var currentFreedBytes: Int64 = 0
    @Published private(set) var isDeleting = false
    @Published var floatingMessage: String?
    @Published var result: CleanupResult?
    @Published var errorMessage: String?

    private let service: PhotoLibraryService
    private var countedDeletionAssetIDs = Set<String>()

    init(assets: [ScreenshotAsset], service: PhotoLibraryService? = nil) {
        self.assets = assets
        self.service = service ?? .shared
    }

    var totalCount: Int {
        assets.count
    }

    var reviewedCount: Int {
        min(currentIndex + 1, totalCount)
    }

    var progressValue: Double {
        guard totalCount > 0 else { return 0 }
        return Double(currentIndex) / Double(totalCount)
    }

    var currentAsset: ScreenshotAsset? {
        guard assets.indices.contains(currentIndex) else { return nil }
        return assets[currentIndex]
    }

    var nextAsset: ScreenshotAsset? {
        let nextIndex = currentIndex + 1
        guard assets.indices.contains(nextIndex) else { return nil }
        return assets[nextIndex]
    }

    var pendingDeletionCount: Int {
        deleteCandidates.count
    }

    var pendingFreedLabel: String {
        ByteCountFormatter.storageString(for: currentFreedBytes)
    }

    var isFinishedReviewing: Bool {
        currentIndex >= assets.count
    }

    func apply(_ decision: ReviewDecision) {
        guard let asset = currentAsset else { return }

        if decision == .delete {
            deleteCandidates.append(asset)
            if let knownSize = asset.sizeInBytes {
                registerFreedBytes(knownSize, for: asset.id)
            } else {
                Task {
                    let resolvedSize = await resolveSize(for: asset)
                    registerFreedBytes(resolvedSize, for: asset.id)
                }
            }
        }

        currentIndex += 1
    }

    func completeReview() async {
        guard !isDeleting else { return }
        isDeleting = true

        await resolvePendingDeletionSizes()

        do {
            try await service.delete(deleteCandidates.map(\.asset))
            result = CleanupResult(
                deletedCount: deleteCandidates.count,
                freedBytes: currentFreedBytes
            )
        } catch {
            errorMessage = error.localizedDescription
        }

        isDeleting = false
    }

    func dismissFloatingMessage() {
        floatingMessage = nil
    }

    private func showFloatingMessage(for bytes: Int64) {
        floatingMessage = "+\(ByteCountFormatter.storageString(for: bytes)) freed"

        Task {
            try? await Task.sleep(for: .seconds(1.1))
            guard !Task.isCancelled else { return }
            if floatingMessage != nil {
                floatingMessage = nil
            }
        }
    }

    private func resolvePendingDeletionSizes() async {
        for candidate in deleteCandidates where !countedDeletionAssetIDs.contains(candidate.id) {
            let resolvedSize = await resolveSize(for: candidate)
            registerFreedBytes(resolvedSize, for: candidate.id)
        }
    }

    private func resolveSize(for screenshot: ScreenshotAsset) async -> Int64 {
        if let knownSize = screenshot.sizeInBytes {
            return knownSize
        }

        let resolvedSize = await service.resolveSize(for: screenshot.asset) ?? 0
        updateSize(resolvedSize, for: screenshot.id)
        return resolvedSize
    }

    private func updateSize(_ size: Int64, for assetID: String) {
        if let index = assets.firstIndex(where: { $0.id == assetID }) {
            assets[index].sizeInBytes = size
        }

        if let index = deleteCandidates.firstIndex(where: { $0.id == assetID }) {
            deleteCandidates[index].sizeInBytes = size
        }
    }

    private func registerFreedBytes(_ bytes: Int64, for assetID: String) {
        guard !countedDeletionAssetIDs.contains(assetID) else { return }
        countedDeletionAssetIDs.insert(assetID)
        currentFreedBytes += bytes
        if bytes > 0 {
            showFloatingMessage(for: bytes)
        }
    }
}
