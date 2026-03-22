import Combine
import Foundation
import Photos

@MainActor
final class HomeViewModel: ObservableObject {
    @Published private(set) var authorizationStatus: PHAuthorizationStatus = .notDetermined
    @Published private(set) var screenshots: [ScreenshotAsset] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isCalculatingSizes = false
    @Published var errorMessage: String?

    private let service: PhotoLibraryService
    private var hasRequestedOnLaunch = false
    private var sizeCalculationTask: Task<Void, Never>?

    init(service: PhotoLibraryService? = nil) {
        self.service = service ?? .shared
        authorizationStatus = self.service.authorizationStatus
    }

    var totalCount: Int {
        screenshots.count
    }

    var totalSizeInBytes: Int64 {
        screenshots.compactMap(\.sizeInBytes).reduce(0, +)
    }

    var formattedTotalSize: String {
        ByteCountFormatter.storageString(for: totalSizeInBytes)
    }

    var storageSummaryText: String {
        if screenshots.isEmpty {
            return formattedTotalSize
        }

        if isCalculatingSizes && totalSizeInBytes == 0 {
            return "Calculating storage…"
        }

        if isCalculatingSizes {
            return "\(formattedTotalSize) so far"
        }

        return formattedTotalSize
    }

    var freeUpTitle: String {
        if totalSizeInBytes == 0 && isCalculatingSizes {
            return "Free Up Space"
        }

        return "Free Up \(formattedTotalSize)"
    }

    var canReview: Bool {
        !screenshots.isEmpty && isAccessGranted
    }

    var isAccessGranted: Bool {
        authorizationStatus == .authorized || authorizationStatus == .limited
    }

    var permissionDescription: String {
        switch authorizationStatus {
        case .denied, .restricted:
            return "Allow photo access in Settings so Screenshot Cleaner can review and delete your screenshots."
        case .limited:
            return "You're using limited access. You can still review the screenshots you've shared with the app."
        default:
            return "We only access screenshots so you can review and clear them quickly."
        }
    }

    func onAppear() {
        guard !hasRequestedOnLaunch else { return }
        hasRequestedOnLaunch = true

        Task {
            await refresh()

            if authorizationStatus == .notDetermined {
                await requestAccess()
            }
        }
    }

    func refresh() async {
        authorizationStatus = service.authorizationStatus

        guard isAccessGranted else {
            sizeCalculationTask?.cancel()
            isCalculatingSizes = false
            screenshots = []
            return
        }

        await loadScreenshots()
    }

    func requestAccess() async {
        authorizationStatus = await service.requestAuthorization()

        guard isAccessGranted else {
            sizeCalculationTask?.cancel()
            isCalculatingSizes = false
            screenshots = []
            return
        }

        await loadScreenshots()
    }

    func openSettings() {
        service.openSettings()
    }

    private func loadScreenshots() async {
        isLoading = true
        let fetched = await service.fetchScreenshots()
        screenshots = fetched
        isLoading = false
        startSizeCalculation()
    }

    private func startSizeCalculation() {
        sizeCalculationTask?.cancel()

        guard !screenshots.isEmpty else {
            isCalculatingSizes = false
            return
        }

        isCalculatingSizes = screenshots.contains(where: { $0.sizeInBytes == nil })

        guard isCalculatingSizes else { return }

        sizeCalculationTask = Task {
            for screenshot in screenshots {
                guard !Task.isCancelled else { return }
                guard screenshot.sizeInBytes == nil else { continue }

                let resolvedSize = await service.resolveSize(for: screenshot.asset)
                guard !Task.isCancelled else { return }

                if let resolvedSize {
                    updateSize(resolvedSize, for: screenshot.id)
                }
            }

            if !Task.isCancelled {
                isCalculatingSizes = false
            }
        }
    }

    private func updateSize(_ size: Int64, for assetID: String) {
        if let index = screenshots.firstIndex(where: { $0.id == assetID }) {
            screenshots[index].sizeInBytes = size
        }
    }
}
