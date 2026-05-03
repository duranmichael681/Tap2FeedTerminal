import SwiftUI

struct CollectView: View {
    let amount: Int
    var confirming: Bool = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 8)

            VStack(spacing: 6) {
                Text("Donation amount")
                    .font(.system(size: 13, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .textCase(.uppercase)
                Text(Self.format(cents: amount))
                    .font(.system(size: 72, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.onSurface)
            }

            NFCRings(active: !confirming)

            VStack(spacing: 6) {
                Text(confirming ? "Processing…" : "Ready to accept payment")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.onSurface)
                Text(confirming
                     ? "Finalizing with Stripe"
                     : "Hold your card or device near the top of the iPhone.")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            if confirming {
                ProgressView().tint(Theme.primary)
            }

            Spacer()
        }
    }

    static func format(cents: Int) -> String {
        let dollars = Double(cents) / 100.0
        return dollars.formatted(.currency(code: "USD"))
    }
}

private struct NFCRings: View {
    let active: Bool
    @State private var pulse = false

    var body: some View {
        ZStack {
            ForEach(0..<3) { i in
                Circle()
                    .stroke(Theme.primary.opacity(0.35), lineWidth: 2)
                    .frame(width: 80, height: 80)
                    .scaleEffect(pulse && active ? 1.8 : 0.6)
                    .opacity(pulse && active ? 0 : 0.9)
                    .animation(
                        active
                            ? .easeOut(duration: 1.8)
                                .repeatForever(autoreverses: false)
                                .delay(Double(i) * 0.6)
                            : .default,
                        value: pulse
                    )
            }
            Circle()
                .fill(Theme.primary)
                .frame(width: 64, height: 64)
            Image(systemName: "creditcard")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(.white)
        }
        .frame(height: 180)
        .onAppear { pulse = true }
    }
}
