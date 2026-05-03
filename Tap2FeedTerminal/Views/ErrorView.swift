import SwiftUI

struct ErrorView: View {
    let message: String
    let onRetry: () -> Void

    var body: some View {
        VStack(spacing: 20) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Theme.error.opacity(0.12))
                    .frame(width: 140, height: 140)
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Theme.error)
            }

            VStack(spacing: 8) {
                Text("Payment failed")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.onSurface)
                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Button(action: onRetry) {
                Text("Try again")
                    .font(.system(size: 16, weight: .bold))
                    .tracking(0.2)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .fill(Theme.primary)
                    )
            }
            .padding(.horizontal, 32)
            .padding(.top, 8)

            Spacer()
        }
    }
}
