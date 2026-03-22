import Photos
import SwiftUI

struct AssetImageView: View {
    let asset: PHAsset
    let targetSize: CGSize
    let contentMode: PHImageContentMode
    let cornerRadius: CGFloat

    @State private var image: UIImage?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Color(uiColor: .secondarySystemBackground))

            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode == .aspectFill ? .fill : .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
            } else {
                ProgressView()
                    .tint(.secondary)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: asset.localIdentifier) {
            PhotoLibraryService.shared.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: contentMode,
                deliveryMode: contentMode == .aspectFill ? .fastFormat : .highQualityFormat,
                resizeMode: contentMode == .aspectFill ? .fast : .exact
            ) { loadedImage in
                image = loadedImage
            }
        }
    }
}
