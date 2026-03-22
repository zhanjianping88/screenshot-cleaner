import Photos
import SwiftUI

struct SwipeReviewView: View {
    @StateObject private var viewModel: SwipeReviewViewModel
    @State private var dragOffset: CGSize = .zero
    @State private var isAnimatingOut = false
    private let onClose: () -> Void

    init(assets: [ScreenshotAsset], onClose: @escaping () -> Void) {
        _viewModel = StateObject(wrappedValue: SwipeReviewViewModel(assets: assets))
        self.onClose = onClose
    }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.97, green: 0.98, blue: 1.0),
                    Color(red: 0.91, green: 0.95, blue: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            if let result = viewModel.result {
                ResultView(result: result) {
                    onClose()
                }
                .transition(.opacity.combined(with: .scale))
            } else {
                reviewContent
            }

            if let floatingMessage = viewModel.floatingMessage {
                floatingToast(message: floatingMessage)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: viewModel.result != nil)
        .alert("Delete Failed", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var reviewContent: some View {
        VStack(spacing: 0) {
            topBar

            Spacer(minLength: 8)

            ZStack {
                if let nextAsset = viewModel.nextAsset {
                    reviewCard(for: nextAsset, isTopCard: false)
                        .scaleEffect(0.94)
                        .offset(y: 18)
                        .opacity(0.55)
                }

                if let currentAsset = viewModel.currentAsset {
                    reviewCard(for: currentAsset, isTopCard: true)
                        .offset(dragOffset)
                        .rotationEffect(.degrees(Double(dragOffset.width / 24)))
                        .gesture(dragGesture)
                } else {
                    completionState
                }
            }
            .frame(maxHeight: .infinity)

            footer
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 18)
    }

    private var topBar: some View {
        VStack(spacing: 16) {
            HStack {
                Text("\(viewModel.reviewedCount) / \(max(viewModel.totalCount, 1))")
                    .font(.headline)

                Spacer()

                if viewModel.pendingDeletionCount > 0 {
                    Text("+\(viewModel.pendingFreedLabel)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.green)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(Color.green.opacity(0.12)))
                }

                Button("Done") {
                    Task {
                        await viewModel.completeReview()
                    }
                }
                .fontWeight(.semibold)
                .disabled(viewModel.isDeleting)
            }

            ProgressView(value: viewModel.progressValue)
                .tint(.blue)
        }
        .padding(.top, 56)
    }

    private func reviewCard(for screenshot: ScreenshotAsset, isTopCard: Bool) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color(uiColor: .secondarySystemBackground))

                AssetImageView(
                    asset: screenshot.asset,
                    targetSize: CGSize(width: 1400, height: 2400),
                    contentMode: .aspectFit,
                    cornerRadius: 22
                )
                .padding(14)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 548)

            VStack(alignment: .leading, spacing: 6) {
                Text("Reviewing Recents")
                    .font(.headline)
                Text("Swipe right to keep, left to clear storage space.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 6)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .stroke(Color.white.opacity(0.7), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(isTopCard ? 0.12 : 0.06), radius: isTopCard ? 24 : 12, y: 12)
    }

    private var completionState: some View {
        VStack(spacing: 18) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 58))
                .foregroundStyle(.green)
            Text("Review complete")
                .font(.system(size: 30, weight: .bold, design: .rounded))
            Text("Apply your selected deletions whenever you're ready.")
                .font(.headline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    private var footer: some View {
        HStack(spacing: 18) {
            compactActionButton(
                title: "Delete",
                systemImage: "xmark",
                tint: .red
            ) {
                triggerSwipe(.delete)
            }

            compactActionButton(
                title: "Keep",
                systemImage: "heart.fill",
                tint: .green
            ) {
                triggerSwipe(.keep)
            }
        }
        .padding(.top, 12)
    }

    private func compactActionButton(
        title: String,
        systemImage: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(tint)
                    .frame(width: 58, height: 58)
                    .background(Circle().fill(tint.opacity(0.12)))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Color.white.opacity(0.82))
            )
        }
        .disabled(viewModel.currentAsset == nil || isAnimatingOut || viewModel.isDeleting)
        .shadow(color: .black.opacity(0.05), radius: 14, y: 8)
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                dragOffset = value.translation
            }
            .onEnded { value in
                let threshold: CGFloat = 120

                if value.translation.width < -threshold {
                    triggerSwipe(.delete)
                } else if value.translation.width > threshold {
                    triggerSwipe(.keep)
                } else {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func triggerSwipe(_ decision: ReviewDecision) {
        guard !isAnimatingOut, viewModel.currentAsset != nil else { return }
        isAnimatingOut = true

        let direction: CGFloat = decision == .delete ? -1 : 1

        withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
            dragOffset = CGSize(width: direction * 520, height: 32)
        }

        Task {
            try? await Task.sleep(for: .milliseconds(180))
            viewModel.apply(decision)

            await MainActor.run {
                dragOffset = .zero
                isAnimatingOut = false
            }

            if viewModel.isFinishedReviewing {
                await viewModel.completeReview()
            }
        }
    }

    private func floatingToast(message: String) -> some View {
        VStack {
            Text(message)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.green)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.92))
                )
                .shadow(color: .black.opacity(0.08), radius: 12, y: 8)

            Spacer()
        }
        .padding(.top, 28)
        .allowsHitTesting(false)
    }
}
