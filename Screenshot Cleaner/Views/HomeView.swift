import Photos
import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel = HomeViewModel()
    @State private var isPresentingReview = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [
                        Color(red: 0.95, green: 0.97, blue: 1.0),
                        Color.white
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        header
                        warningBanner
                        permissionSection
                        screenshotGrid
                        Color.clear
                            .frame(height: 118)
                    }
                    .padding(20)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .task {
                viewModel.onAppear()
            }
            .refreshable {
                await viewModel.refresh()
            }
            .fullScreenCover(isPresented: $isPresentingReview, onDismiss: {
                Task { await viewModel.refresh() }
            }) {
                SwipeReviewView(
                    assets: viewModel.screenshots,
                    onClose: {
                        isPresentingReview = false
                    }
                )
            }
            .alert("Photo Access", isPresented: Binding(
                get: { viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
            .safeAreaInset(edge: .bottom) {
                VStack {
                    actionButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 12)
                .background(
                    LinearGradient(
                        colors: [
                            Color.white.opacity(0),
                            Color.white.opacity(0.96)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Screenshots")
                .font(.system(size: 38, weight: .bold, design: .rounded))

            Text("\(viewModel.totalCount) screenshots • \(viewModel.storageSummaryText)")
                .font(.headline)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 12)
    }

    private var warningBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Color.red)

            VStack(alignment: .leading, spacing: 4) {
                Text("Your storage is almost full")
                    .font(.headline)
                Text("Review unused screenshots and reclaim space without losing the photos you want to keep.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.white.opacity(0.84))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(Color.red.opacity(0.12), lineWidth: 1)
        )
        .shadow(color: Color.red.opacity(0.06), radius: 18, y: 10)
    }

    @ViewBuilder
    private var permissionSection: some View {
        if !viewModel.isAccessGranted {
            VStack(alignment: .leading, spacing: 12) {
                Text("Photo permission needed")
                    .font(.headline)

                Text(viewModel.permissionDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button(viewModel.authorizationStatus == .notDetermined ? "Allow Access" : "Open Settings") {
                    Task {
                        if viewModel.authorizationStatus == .notDetermined {
                            await viewModel.requestAccess()
                        } else {
                            viewModel.openSettings()
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.9))
            )
        } else if viewModel.authorizationStatus == .limited {
            HStack {
                Image(systemName: "photo.badge.checkmark")
                    .foregroundStyle(.blue)
                Text(viewModel.permissionDescription)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.blue.opacity(0.08))
            )
        }
    }

    @ViewBuilder
    private var screenshotGrid: some View {
        if viewModel.isLoading {
            VStack(spacing: 16) {
                ProgressView()
                Text("Loading screenshots…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 40)
        } else if viewModel.screenshots.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text(viewModel.isAccessGranted ? "No screenshots found" : "Waiting for photo access")
                    .font(.headline)
                Text(viewModel.isAccessGranted ? "You're all caught up." : "Approve photo access to start reviewing screenshots.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.9))
            )
        } else {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(viewModel.screenshots) { screenshot in
                    AssetImageView(
                        asset: screenshot.asset,
                        targetSize: CGSize(width: 260, height: 260),
                        contentMode: .aspectFill,
                        cornerRadius: 18
                    )
                    .frame(height: 126)
                }
            }
        }
    }

    private var actionButton: some View {
        Button {
            isPresentingReview = true
        } label: {
            HStack {
                Image(systemName: "sparkles")
                Text(viewModel.freeUpTitle)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color.blue)
        .disabled(!viewModel.canReview)
        .clipShape(Capsule())
        .shadow(color: Color.blue.opacity(0.22), radius: 18, y: 12)
    }
}
