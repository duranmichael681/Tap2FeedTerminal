# Tap2Feed Terminal — Native iOS App

Native iOS app that turns an iPhone into a contactless card reader for the Tap2Feed kiosk, using **Stripe Terminal + Tap to Pay on iPhone** via Stripe's official `StripeTerminal` iOS SDK.

---

## 1. Scope

- **What it does**: accepts card / Apple Pay taps on an iPhone, runs the payment through Stripe, notifies the backend on success so the kiosk can update.
- **What it is not**: a consumer app, a full POS, or a multi-platform product. One screen, one job, iPhone only.
- **Who installs it**: Tap2Feed staff, via TestFlight.

---

## 2. Stack

| Layer | Choice | Notes |
|---|---|---|
| Language | **Swift 5.9+** | `async/await` throughout — no completion handlers in our code |
| UI | **SwiftUI** | Single screen, state-machine-driven |
| Stripe SDK | **[`StripeTerminal`](https://github.com/stripe/stripe-terminal-ios)** | Official. Pinned to **exact version 5.4.0** (released 2026-03-30). Added via SPM. |
| State | `@Observable` (iOS 17+) / `ObservableObject` fallback | One container, no Redux-style machinery |
| Networking | `URLSession` + `async/await` | No third-party HTTP client |
| Min iOS | **16.7** | Tap to Pay requires 16.4; 16.7 is safer |
| Device | **iPhone XS or newer** | Apple hardware requirement |

> Why native, not Flutter: Stripe ships no official Flutter plugin. The community `mek_stripe_terminal` plugin has release-cadence risk. Native Swift is ~200 lines and removes a dependency that could break the week of the event.

---

## 3. Prerequisites — approvals are the critical path

Framework choice is cheap. Approvals are what blocks going live.

### 3.1 Apple entitlement
Request `com.apple.developer.proximity-reader.payment.acceptance`.
- Apple Developer portal → **Certificates, IDs & Profiles** → App ID → enable **Tap to Pay on iPhone**
- Paid Apple Developer Program membership on a **Team** (not Individual personal)
- Approval: 2–5 business days

### 3.2 Stripe approval
- Stripe Dashboard → **Terminal → Tap to Pay on iPhone → Request access**
- Approval: 1–2 business days

### 3.3 App Store Connect
- Create app record with bundle ID `com.tap2feed.terminal`
- Set up TestFlight internal testing group
- Add testers by Apple ID email

**Simulated-reader development works without §3.1 and §3.2.** Real card taps do not.

---

## 4. Architecture

```
┌──────────────────┐   POST /payments          ┌─────────────────┐
│  React Kiosk     │ ────────────────────────► │                 │
│  (web, on TV)    │ ◄──────── SSE ─────────── │  Backend API    │
└──────────────────┘       status updates      │  (Node/Express) │
                                                │                 │
┌──────────────────┐   POST /connection_token   │                 │
│  Native iOS      │ ────────────────────────► │                 │
│  Terminal App    │ ◄────── long-poll ───────  │                 │
│  (Swift/SwiftUI) │    for next pending PI     └────────┬────────┘
└──────────────────┘                                      │
         │                                                │
         │  Terminal.shared.retrievePaymentIntent         │
         │  collectPaymentMethod (NFC tap)                │
         │  confirmPaymentIntent                          ▼
         └──────────────────────────────────────► Stripe API
```

### Flow
1. Donor taps an amount on the kiosk.
2. Kiosk → backend: `POST /payments { amount }`.
3. Backend creates a Stripe `PaymentIntent`, stores `{ id, amount, status: 'pending' }`.
4. iOS app (long-polling `/payments/next-pending`) receives `{ id, clientSecret, amount }`.
5. App calls `Terminal.shared.retrievePaymentIntent(clientSecret:)`.
6. UI shows "Hold card near top of iPhone"; iOS presents Apple's native Tap to Pay sheet.
7. `Terminal.shared.collectPaymentMethod(paymentIntent)` → donor taps card / Apple Pay.
8. `Terminal.shared.confirmPaymentIntent(paymentIntent)` → payment processed.
9. App → backend: `POST /payments/:id/confirm`.
10. Backend verifies final state in Stripe, updates status to `succeeded`, pushes via SSE.
11. Kiosk animates meal counter + new contribution row.

---

## 5. Backend contract

(The React kiosk and iOS app share one backend.)

| Method | Path | Purpose |
|---|---|---|
| POST | `/connection_token` | Returns `{ secret }` from `stripe.terminal.connectionTokens.create()`. The iOS SDK calls this whenever it needs auth. |
| GET  | `/payments/next-pending` | Long-poll (20 s) for the next `pending` PaymentIntent. Returns `{ id, clientSecret, amount }` or `204 No Content`. |
| POST | `/payments/:id/confirm` | Called after the SDK collects + confirms on-device; marks the PI as final server-side and notifies the kiosk via SSE. |
| POST | `/payments` | (Called by the kiosk, not the phone.) Creates the PaymentIntent. |

Example connection token endpoint (Node/Express):
```js
app.post("/connection_token", async (_req, res) => {
  const token = await stripe.terminal.connectionTokens.create();
  res.json({ secret: token.secret });
});
```

---

## 6. Xcode project layout

```
Tap2FeedTerminal.xcodeproj/
Tap2FeedTerminal/
├── Tap2FeedTerminalApp.swift       @main; injects AppState into RootView
├── AppState.swift                  @Observable container; owns TerminalManager + PaymentState
├── PaymentState.swift              enum Phase { idle, collecting, confirming, success, error }
├── BackendClient.swift             async URLSession wrapper for /connection_token, /payments/*
├── TerminalManager.swift           wraps Terminal.shared; ConnectionTokenProvider; discover/connect/collect/confirm
├── Views/
│   ├── RootView.swift              switch over PaymentState.phase
│   ├── IdleView.swift              "Waiting for donation…" + pulsing glyph
│   ├── CollectView.swift           "Hold card near top of iPhone"
│   ├── SuccessView.swift           Checkmark + amount; auto-dismiss after 2 s
│   └── ErrorView.swift             Message + Retry / Cancel
└── Assets.xcassets/
```

The project uses Xcode 16's `PBXFileSystemSynchronizedRootGroup`, so new `.swift` files dropped into `Tap2FeedTerminal/` are picked up automatically.

---

## 7. Xcode configuration

### 7.1 Build settings (target: `Tap2FeedTerminal`)
- `IPHONEOS_DEPLOYMENT_TARGET = 16.7`
- `PRODUCT_BUNDLE_IDENTIFIER = com.tap2feed.terminal`
- `SWIFT_VERSION = 5.0` (toolchain compiles Swift 5.9 features)
- `GENERATE_INFOPLIST_FILE = YES` (keys set via `INFOPLIST_KEY_*` below)

### 7.2 Info.plist keys (as `INFOPLIST_KEY_*` build settings)
| Key | Value |
|---|---|
| `NSLocationWhenInUseUsageDescription` | `Tap to Pay on iPhone uses location to comply with payment regulations.` |
| `NFCReaderUsageDescription` | `Accept contactless card payments at the event.` |

### 7.3 Swift Package Manager
- Xcode → File → Add Package Dependencies…
- URL: `https://github.com/stripe/stripe-terminal-ios`
- Version rule: **Exact version** `5.4.0`
- Add product `StripeTerminal` to the `Tap2FeedTerminal` target

### 7.4 Capabilities (Signing & Capabilities tab)
- **Tap to Pay on iPhone** — greyed out until §3.1 is approved; add later
- Signing Team: paid Apple Developer team
- Automatic signing on

---

## 8. State machine

```
  idle ──(pending PI received)──► collecting ──(tap succeeded)──► confirming
    ▲                                │                                 │
    │                                └──(cancel / timeout)───► error ──┤
    │                                                                  │
    └────── success ◄───(backend confirm ok)───────────────────────────┘
                    (auto-dismiss 2 s)
```

`TerminalManager` owns SDK lifecycle (init, discover, connect, retrieve, collect, confirm).
`PaymentState` owns the screen phase. Views are dumb — they render the phase.

```swift
enum Phase: Equatable {
    case idle
    case collecting(amount: Int)        // cents
    case confirming(amount: Int)
    case success(amount: Int)
    case error(String)
}
```

---

## 9. Milestones

| # | Deliverable | Blocks on |
|---|---|---|
| M0 | Approvals (§3.1, §3.2) submitted | — |
| M1 | Backend skeleton: `/connection_token`, `/payments/*` | — |
| M2 | Xcode project scaffolded, SPM integrated, builds on device, idles on `IdleView`, simulated reader connects | Xcode, iPhone |
| M3 | Full round-trip with test PaymentIntent + simulated card | M2 + M1 |
| M4 | Tap to Pay capability enabled; round-trip on real card tap | M3 + §3.1 + §3.2 |
| M5 | First TestFlight build uploaded | M4 |
| M6 | Rehearsal: kiosk + phone on same network, real card tap | M5 |

---

## 10. SDK reference — key APIs (StripeTerminal 5.4.0)

```swift
// Init (in AppDelegate or app startup)
Terminal.setTokenProvider(self) // self conforms to ConnectionTokenProvider

// Discover + connect Tap to Pay (simulated for dev, real post-entitlement)
let config = try TapToPayDiscoveryConfigurationBuilder()
    .setSimulated(true)          // flip to false once entitlement lands
    .build()
let connectConfig = try TapToPayConnectionConfigurationBuilder(delegate: self)
    .build()
let easyConfig = TapToPayEasyConnectConfiguration(
    discoveryConfig: config,
    connectionConfig: connectConfig
)
let reader = try await Terminal.shared.easyConnect(easyConfig)

// Simulated card (dev only)
Terminal.shared.simulatorConfiguration.simulatedCard = SimulatedCard(type: .visa)

// Payment flow
let pi = try await Terminal.shared.retrievePaymentIntent(clientSecret: secret)
_ = try await Terminal.shared.collectPaymentMethod(pi)
_ = try await Terminal.shared.confirmPaymentIntent(pi)
```

The SDK's completion-handler methods all have `async` variants in 5.4.0. If you encounter one that doesn't, wrap with `withCheckedThrowingContinuation` and leave a `// TODO` noting it.

---

## 11. Development tips

- **Simulated reader works without the entitlement.** Use it for all logic/flow development while approvals are in flight.
- **Tap to Pay does not work in the iOS Simulator.** Real iPhone XS+ required from M4 on. Simulated *reader* (SDK-level) still requires a real device because the SDK attests the hardware.
- **Stripe publishes test cards** for Tap to Pay test mode: <https://docs.stripe.com/terminal/references/testing>.
- The SDK Example app is the most honest documentation: <https://github.com/stripe/stripe-terminal-ios/tree/master/Example/Example>.

---

## 12. Known gotchas

- **First connect prompts for Apple's Tap to Pay terms** — expected once per device.
- **Location services must be ON** at the device level or the SDK refuses to connect.
- **No VPN / proxy** during payment — Apple's attestation can fail through corporate networks.
- **App must be foreground.** Tap to Pay does not work in background.
- **Stripe test mode rate limit**: ~10 payments/min per account. Don't spam the demo.
- **Pin SDK to exact version.** Do not bump `StripeTerminal` the week of the event.
- **Concurrency**: the SDK dispatches delegate callbacks on arbitrary threads. All UI state mutations must hop back to `@MainActor`. `AppState` is `@MainActor` to enforce this.

---

## 13. Links

- SDK: <https://github.com/stripe/stripe-terminal-ios>
- SDK example app: <https://github.com/stripe/stripe-terminal-ios/tree/master/Example/Example>
- Stripe Tap to Pay on iPhone docs: <https://docs.stripe.com/terminal/payments/setup-reader/tap-to-pay>
- Apple entitlement request: <https://developer.apple.com/contact/request/tap-to-pay-on-iphone>
- Stripe test cards for Terminal: <https://docs.stripe.com/terminal/references/testing>
- TestFlight: <https://developer.apple.com/testflight/>

---

## 14. Open questions

- Connection method between backend and phone: long-poll (simplest) vs WebSocket vs SSE? → default to long-poll for the demo.
- Who is the Apple Team Agent? Entitlement request needs their Apple ID.
- Backend hosting: existing server, or new (Vercel / Render / Fly)?
- Do we need email/SMS receipts? → default: no for the demo.
