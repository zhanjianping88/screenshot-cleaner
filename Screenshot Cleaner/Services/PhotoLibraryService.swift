import Photos
import SwiftUI
import UIKit

final class PhotoLibraryService {
    static let shared = PhotoLibraryService()

    private let imageManager = PHCachingImageManager()
    private let sizeCache = NSCache<NSString, NSNumber>()

    private init() {
        imageManager.allowsCachingHighQualityImages = false
    }

    var authorizationStatus: PHAuthorizationStatus {
        PHPhotoLibrary.authorizationStatus(for: .readWrite)
    }

    func requestAuthorization() async -> PHAuthorizationStatus {
        await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                continuation.resume(returning: status)
            }
        }
    }

    func fetchScreenshots() async -> [ScreenshotAsset] {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let options = PHFetchOptions()
                options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
                options.predicate = NSPredicate(
                    format: "mediaType == %d AND ((mediaSubtype & %d) != 0)",
                    PHAssetMediaType.image.rawValue,
                    PHAssetMediaSubtype.photoScreenshot.rawValue
                )

                let results = PHAsset.fetchAssets(with: options)
                var assets: [ScreenshotAsset] = []
                assets.reserveCapacity(results.count)

                results.enumerateObjects { asset, _, _ in
                    assets.append(
                        ScreenshotAsset(
                            asset: asset,
                            sizeInBytes: self.cachedSize(for: asset)
                        )
                    )
                }

                continuation.resume(returning: assets)
            }
        }
    }

    func requestImage(
        for asset: PHAsset,
        targetSize: CGSize,
        contentMode: PHImageContentMode = .aspectFill,
        deliveryMode: PHImageRequestOptionsDeliveryMode = .opportunistic,
        resizeMode: PHImageRequestOptionsResizeMode = .fast,
        completion: @escaping (UIImage?) -> Void
    ) {
        let options = PHImageRequestOptions()
        options.deliveryMode = deliveryMode
        options.resizeMode = resizeMode
        options.isNetworkAccessAllowed = true

        imageManager.requestImage(
            for: asset,
            targetSize: targetSize,
            contentMode: contentMode,
            options: options
        ) { image, _ in
            completion(image)
        }
    }

    func resolveSize(for asset: PHAsset) async -> Int64? {
        if let cached = cachedSize(for: asset) {
            return cached
        }

        if let fileURL = await requestFullSizeURL(for: asset),
           let fileSize = fileSize(at: fileURL) {
            cache(size: fileSize, for: asset)
            return fileSize
        }

        if let streamedSize = await streamFileSize(for: asset) {
            cache(size: streamedSize, for: asset)
            return streamedSize
        }

        return nil
    }

    func delete(_ assets: [PHAsset]) async throws {
        guard !assets.isEmpty else { return }

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }

                if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: NSError(
                        domain: "ScreenshotCleaner",
                        code: -1,
                        userInfo: [NSLocalizedDescriptionKey: "Unable to delete the selected screenshots."]
                    ))
                }
            }
        }
    }

    func openSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func cachedSize(for asset: PHAsset) -> Int64? {
        sizeCache.object(forKey: asset.localIdentifier as NSString)?.int64Value
    }

    private func cache(size: Int64, for asset: PHAsset) {
        sizeCache.setObject(NSNumber(value: size), forKey: asset.localIdentifier as NSString)
    }

    private func requestFullSizeURL(for asset: PHAsset) async -> URL? {
        await withCheckedContinuation { continuation in
            let options = PHContentEditingInputRequestOptions()
            options.isNetworkAccessAllowed = true

            asset.requestContentEditingInput(with: options) { input, _ in
                continuation.resume(returning: input?.fullSizeImageURL)
            }
        }
    }

    private func fileSize(at url: URL) -> Int64? {
        do {
            let values = try url.resourceValues(forKeys: [.fileSizeKey])
            if let size = values.fileSize {
                return Int64(size)
            }

            let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
            if let size = attributes[.size] as? NSNumber {
                return size.int64Value
            }
        } catch {
            return nil
        }

        return nil
    }

    private func streamFileSize(for asset: PHAsset) async -> Int64? {
        guard let resource = PHAssetResource.assetResources(for: asset).first else {
            return nil
        }

        return await withCheckedContinuation { continuation in
            let options = PHAssetResourceRequestOptions()
            options.isNetworkAccessAllowed = true

            var totalBytes: Int64 = 0

            PHAssetResourceManager.default().requestData(for: resource, options: options) { data in
                totalBytes += Int64(data.count)
            } completionHandler: { error in
                continuation.resume(returning: error == nil ? totalBytes : nil)
            }
        }
    }
}
