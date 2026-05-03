import SwiftUI

struct IdleView: View {
    @State private var pulse = false
    @State private var breathe = false

    var body: some View {
        VStack(spacing: 28) {
            Spacer()

            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(Theme.primary.opacity(0.25), lineWidth: 2)
                        .frame(width: 160, height: 160)
                        .scaleEffect(pulse ? 1.4 : 0.8)
                        .opacity(pulse ? 0 : 0.9)
                        .animation(
                            .easeOut(duration: 2.4)
                                .repeatForever(autoreverses: false)
                                .delay(Double(i) * 0.8),
                            value: pulse
                        )
                }
                Circle()
                    .fill(Theme.primary.opacity(0.1))
                    .frame(width: 140, height: 140)
                    .scaleEffect(breathe ? 1.04 : 0.96)
                    .animation(
                        .easeInOut(duration: 2.2).repeatForever(autoreverses: true),
                        value: breathe
                    )
                Image(systemName: "wave.3.right")
                    .font(.system(size: 54, weight: .regular))
                    .foregroundStyle(Theme.primary)
            }

            VStack(spacing: 8) {
                Text("Ready to accept a donation")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.onSurface)
                Text("Tap a card on the back of this iPhone when prompted")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(Theme.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            Spacer()

            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("Secured by Stripe · Tap to Pay on iPhone")
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(Theme.onSurfaceVariant.opacity(0.7))
            .padding(.bottom, 24)
        }
        .onAppear {
            pulse = true
            breathe = true
        }
    }
}
