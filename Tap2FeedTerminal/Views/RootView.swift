import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var app

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: 0xfdfcf6),
                    Theme.background,
                    Color(hex: 0xeaf3e6)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                if showsHeader {
                    BrandHeader()
                }
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var showsHeader: Bool {
        if case .success = app.payment.phase { return false }
        return true
    }

    @ViewBuilder
    private var content: some View {
        switch app.payment.phase {
        case .idle:
            IdleView()
        case .collecting(let amount):
            CollectView(amount: amount)
        case .confirming(let amount):
            CollectView(amount: amount, confirming: true)
        case .success(let amount):
            SuccessView(amount: amount)
        case .error(let message):
            ErrorView(message: message) { app.payment.phase = .idle }
        }
    }
}
