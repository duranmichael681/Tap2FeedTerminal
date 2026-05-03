import SwiftUI

struct BrandHeader: View {
    var body: some View {
        VStack(spacing: 12) {
            LogoMark()
                .frame(width: 64, height: 64)

            Text("Tap2Feed")
                .font(.system(size: 44, weight: .bold, design: .serif))
                .tracking(0.5)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Theme.primary, Theme.primaryContainer, Theme.secondaryContainer],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .shadow(color: Theme.primary.opacity(0.18), radius: 8, x: 0, y: 3)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 18)
        .padding(.bottom, 16)
    }
}

private struct LogoMark: View {
    @State private var sheen = false

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: 0xa3f69c),
                            Theme.primaryContainer,
                            Theme.primary
                        ],
                        center: UnitPoint(x: 0.3, y: 0.3),
                        startRadius: 2,
                        endRadius: 60
                    )
                )
                .shadow(color: Theme.primary.opacity(0.35), radius: 10, x: 0, y: 4)

            Circle()
                .stroke(Color.white.opacity(0.35), lineWidth: 1.2)
                .padding(2)

            LeafMark()
                .fill(
                    LinearGradient(
                        colors: [.white, Color.white.opacity(0.85)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 30, height: 32)
                .shadow(color: Theme.primary.opacity(0.4), radius: 2, x: 0, y: 1)
                .rotationEffect(.degrees(sheen ? -3 : 3))
                .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true), value: sheen)
        }
        .onAppear { sheen = true }
    }
}

private struct LeafMark: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height
        let s = CGPoint(x: rect.midX, y: rect.minY + h * 0.08)
        var p = Path()
        p.move(to: s)
        p.addCurve(
            to: CGPoint(x: rect.minX + w * 0.18, y: rect.minY + h * 0.62),
            control1: CGPoint(x: rect.midX + w * 0.18, y: rect.minY + h * 0.25),
            control2: CGPoint(x: rect.minX + w * 0.18, y: rect.minY + h * 0.42)
        )
        p.addArc(
            center: CGPoint(x: rect.midX, y: rect.minY + h * 0.62),
            radius: w * 0.32,
            startAngle: .degrees(180),
            endAngle: .degrees(0),
            clockwise: false
        )
        p.addCurve(
            to: s,
            control1: CGPoint(x: rect.maxX - w * 0.18, y: rect.minY + h * 0.42),
            control2: CGPoint(x: rect.midX - w * 0.18, y: rect.minY + h * 0.25)
        )
        p.closeSubpath()

        p.move(to: CGPoint(x: rect.midX, y: rect.minY + h * 0.25))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.minY + h * 0.85))
        return p
    }
}
