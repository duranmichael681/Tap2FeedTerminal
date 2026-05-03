import SwiftUI
import AudioToolbox

struct SuccessView: View {
    let amount: Int
    @State private var fill = false
    @State private var rings = false
    @State private var show = false

    var body: some View {
        GeometryReader { geo in
            let cover = max(geo.size.width, geo.size.height) * 2.4

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                Theme.primaryContainer,
                                Theme.primary,
                                Color(hex: 0x094a14)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: cover / 2
                        )
                    )
                    .frame(width: cover, height: cover)
                    .scaleEffect(fill ? 1.0 : 0.0)
                    .animation(.easeOut(duration: 1.2), value: fill)

                ForEach(0..<3) { i in
                    Circle()
                        .stroke(Color.white.opacity(0.55), lineWidth: 2)
                        .frame(width: 180, height: 180)
                        .scaleEffect(rings ? 6.0 : 0.15)
                        .opacity(rings ? 0 : 0.85)
                        .animation(
                            .easeOut(duration: 1.6).delay(0.15 + Double(i) * 0.22),
                            value: rings
                        )
                }
                .allowsHitTesting(false)

                VStack(spacing: 22) {
                    Spacer()

                    ZStack {
                        Circle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 200, height: 200)
                            .scaleEffect(show ? 1 : 0.5)
                            .opacity(show ? 1 : 0)
                            .animation(.easeOut(duration: 0.5).delay(0.5), value: show)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 132, height: 132)
                            .shadow(color: .white.opacity(0.55), radius: 30, x: 0, y: 0)
                            .scaleEffect(show ? 1 : 0.3)
                            .opacity(show ? 1 : 0)
                            .animation(.spring(response: 0.45, dampingFraction: 0.62).delay(0.55), value: show)
                        Image(systemName: "checkmark")
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(Theme.primary)
                            .scaleEffect(show ? 1 : 0.3)
                            .opacity(show ? 1 : 0)
                            .animation(.spring(response: 0.5, dampingFraction: 0.6).delay(0.7), value: show)
                    }

                    VStack(spacing: 6) {
                        Text("Thank you!")
                            .font(.system(size: 36, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text(CollectView.format(cents: amount))
                            .font(.system(size: 50, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                        Text("Meals have been added to today's impact.")
                            .font(.system(size: 15))
                            .foregroundStyle(.white.opacity(0.85))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 32)
                    }
                    .opacity(show ? 1 : 0)
                    .offset(y: show ? 0 : 14)
                    .animation(.easeOut(duration: 0.5).delay(0.8), value: show)

                    Spacer()
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            fill = true
            rings = true
            show = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            AudioServicesPlaySystemSound(1025)
        }
    }
}
