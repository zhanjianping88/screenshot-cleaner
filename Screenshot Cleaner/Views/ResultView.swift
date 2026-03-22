import SwiftUI

struct ResultView: View {
    let result: CleanupResult
    let onDone: () -> Void

    @State private var isVisible = false

    var body: some View {
        VStack(spacing: 22) {
            Spacer(minLength: 20)

            ZStack {
                Circle()
                    .stroke(Color.blue.opacity(0.12), lineWidth: 18)
                    .frame(width: 184, height: 184)

                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue, Color.cyan],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 122, height: 122)

                Image(systemName: "checkmark")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.white)
            }
            .scaleEffect(isVisible ? 1 : 0.84)
            .opacity(isVisible ? 1 : 0)

            VStack(spacing: 10) {
                Text("You deleted \(result.deletedCount) screenshots")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)

                Text("Freed \(ByteCountFormatter.storageString(for: result.freedBytes))")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(.green)

                Text("Your library feels lighter already.")
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
            .opacity(isVisible ? 1 : 0)
            .offset(y: isVisible ? 0 : 12)

            VStack(spacing: 14) {
                metricRow(title: "Items Removed", value: "\(result.deletedCount)")
                metricRow(title: "Storage Freed", value: ByteCountFormatter.storageString(for: result.freedBytes))
            }
            .padding(22)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Color.white.opacity(0.78))
            )
            .opacity(isVisible ? 1 : 0)

            Spacer(minLength: 16)

            Button("Done", action: onDone)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
                .background(
                    Capsule()
                        .fill(Color.blue)
                )
                .foregroundStyle(.white)
                .contentShape(Rectangle())
                .shadow(color: Color.blue.opacity(0.22), radius: 16, y: 10)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 28)
        .onAppear {
            withAnimation(.spring(response: 0.52, dampingFraction: 0.84)) {
                isVisible = true
            }
        }
    }

    private func metricRow(title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.bold)
        }
    }
}
