# Tap2Feed Terminal — Developer Handoff

Native iOS app (Swift / SwiftUI) that turns an iPhone into a Stripe Tap to Pay
reader for the Tap2Feed kiosk. Connects via a Fly.io WebSocket bridge to the
React kiosk; processes the card on-device with Stripe Terminal SDK; finalizes
server-side via the TYI backend.

This doc is the snapshot of where things stand and what's blocking deployment.

---

## 0. Current app state — IMPORTANT

**The app is staying in DEMO MODE (`Config.demoMode = true`) for now.**

We are intentionally NOT running real-money taps until the Apple Tap to Pay
distribution authorization is fully sorted (see §5.1 — current entitlement
scope is Dev/Ad Hoc only, and we're working to broaden it). Until that's
resolved:

- `Config.demoMode` MUST remain `true` on `main`
- `Config.useSimulatedReader` stays `true` for safe iteration
- Do NOT flip either flag to `false` and commit — even for a quick test
- Real-card behavior has been verified once on a dev device; that's enough
  evidence for now. No further live taps until Apple auth is in place.

There is a local working-tree edit on the previous owner's machine that
flips `demoMode` to `false` — **do not commit that change**. The committed
state on `main` is the correct one (`demoMode = true`).

When Apple authorization for full Tap to Pay distribution is approved,
that's the point to flip `demoMode = false`, rebuild, and redistribute.

---

## 1. Repo layout

```
IosTerminal/
├── Tap2FeedTerminal.xcodeproj/        # use this one (renamed)
├── 2F.xcodeproj/                      # legacy, ignore
├── DEMO_CHECKLIST.md                  # demo-day runbook
├── TERMINAL_APP.md                    # original architecture spec
├── context.MD                         # this file
└── Tap2FeedTerminal/
    ├── Tap2FeedTerminalApp.swift      # @main
    ├── AppState.swift                 # @Observable container
    ├── PaymentState.swift             # phase enum (idle/collecting/confirming/success/error)
    ├── Config.swift                   # all tunables (URLs, flags)
    ├── Secrets.swift                  # gitignored — kiosk + bridge creds
    ├── Secrets.swift.example          # template
    ├── BridgeClient.swift             # WebSocket client to Fly.io bridge
    ├── BridgeMessage.swift            # wire format
    ├── TYIClient.swift                # backend HTTP client (kiosk auth, tap2pay endpoints)
    ├── TerminalManager.swift          # wraps StripeTerminal SDK, runs collect+confirm
    ├── PaymentCoordinator.swift       # ties bridge events → terminal flow → backend confirm
    ├── Theme.swift
    ├── Tap2FeedTerminal.entitlements
    └── Views/                         # RootView, IdleView, CollectView, SuccessView, ErrorView
```

Stripe Terminal pinned to **5.4.0** via SPM. Min iOS **16.7**. Bundle ID
`com.tap2feed.terminal`.

---

## 2. Architecture (current, working)

```
React Kiosk ──► TYI Backend (v9.api.trackyourimpact.io)
     │              │
     │              └─ creates PaymentIntent (POST /tap2pay/payments)
     │
     └─► Fly.io bridge (wss://tap2feed-bridge.fly.dev) ──► iPhone (this app)
                  shared-secret auth                          │
                                                              ▼
                                              StripeTerminal SDK on-device
                                              retrieve → collect → confirm
                                                              │
                                                              ▼
                                              POST /tap2pay/payments/:stripeId/confirm
                                                              │
                                                              ▼
                                              backend creates Donation row + SSE → kiosk
```

Bridge secret + kiosk creds live in `Secrets.swift` (gitignored). Live
end-to-end was verified on a real iPhone (commit `f314747`).

---

## 3. What is DONE

- Apple Tap to Pay entitlement approved (dev/Ad Hoc profile only — see §5)
- Stripe Tap to Pay approved, iPhone registered as Mobile Phone Reader
- Backend live at `https://v9.api.trackyourimpact.io` (live mode, GBP-only)
- Fly.io bridge deployed, always-on, shared-secret auth
- iOS app:
  - WebSocket bridge client + reconnection logic
  - Kiosk JWT auth flow (`POST /auth/kiosk/token`)
  - `POST /tap2pay/payments` → SDK retrieve/collect/confirm → `POST /tap2pay/payments/:stripeId/confirm`
  - Simulated reader path works (`Config.useSimulatedReader = true`)
  - Real card tap verified on dev iPhone
- `Config.demoMode = true` on `main` — held in demo mode pending Apple
  Tap to Pay distribution authorization (see §0)
- Default campaign ID: 66. Stripe Location: UK.

---

## 4. What is LEFT before deployment

### 4.1 Local uncommitted changes that need a decision
`git status` shows working-tree edits not yet committed:

- `Tap2FeedTerminal.entitlements` — Tap to Pay entitlement key was **removed
  locally**. This was likely done while troubleshooting an Ad Hoc export.
  **Must be restored** before any build that needs to take a real card. The
  app will run without it, but `Terminal.shared` will fail at connect-time.
- `Config.swift` — `demoMode` flipped to `false` (correct for prod)
- `PaymentCoordinator.swift` — switched from `runCollectOnly` to `runPayment`
  (correct — uses the full SDK confirm path)
- `Secrets.swift.example` — minor cleanup
- `2F.xcodeproj/project.pbxproj` — stale legacy project; consider deleting
  the whole `2F.xcodeproj` directory since `Tap2FeedTerminal.xcodeproj` is
  the live one
- New `AppIcon-1024.png` + `Contents.json` — icon work, looks intentional

Two `.xcdistributionlogs` directories are present from earlier failed
distribution attempts; safe to delete.

### 4.2 Build / signing
- Restore the `com.apple.developer.proximity-reader.payment.acceptance`
  entitlement in `Tap2FeedTerminal.entitlements`
- Confirm the Xcode signing profile in use is **Development** or **Ad Hoc**
  (NOT App Store / TestFlight — see §5)
- Confirm Tap to Pay capability is checked in Signing & Capabilities

### 4.3 Setup for the new dev
- Copy `Secrets.swift.example` → `Secrets.swift` and fill in the values
  from §9.1 below
- Open `Tap2FeedTerminal.xcodeproj` (not `2F.xcodeproj`)
- Plug in a registered iPhone XS or newer, iOS 16.7+
- Accept the Tap to Pay terms on the device (Settings → Wallet) once

---

## 5. Deployment blockers (read this first)

### 5.1 TestFlight is NOT an option right now
Per current Apple/Stripe approval scope, **Tap to Pay on iPhone is approved
for Development and Ad Hoc distribution only on this account.** TestFlight
and App Store builds will be rejected by Apple's entitlement check at upload
or fail to acquire a Tap to Pay session at runtime.

What this means for deployment:

- **Cannot** distribute via TestFlight
- **Cannot** submit to the App Store
- **Can** install via Xcode cable to registered devices (Development)
- **Can** export an Ad Hoc `.ipa` and install on devices whose UDIDs are in
  the provisioning profile (up to 100 / year)

To unblock TestFlight: re-apply for the entitlement with App Store
distribution scope through Apple Developer Support, then re-request from
Stripe. Allow 1–2 weeks.

### 5.2 Per-device kiosk credentials
Each iPhone needs its own `kioskId` + `kioskSecret`. The backend issues
these (one row per device). For multi-device rollout, ask the backend dev
to provision additional kiosk records.

### 5.3 Stripe live mode = real money
Once `Config.demoMode = false` is flipped, every successful tap is a real
charge. We are deliberately staying in demo mode (§0) until Apple auth is
sorted. When the time comes to flip, coordinate with the backend dev to
confirm Stripe live keys and run one $1 reconciliation tap before any
public-facing use.

### 5.4 Runtime requirements (per device)
- iPhone XS or newer, iOS 16.7+
- App must be foregrounded (Tap to Pay does not work in background)
- Wi-Fi or cellular ON, **VPN OFF**, Location services ON
- Apple ID signed in, Tap to Pay terms accepted on device

---

## 6. Recommended deployment path (Ad Hoc)

1. Restore entitlement (§4.1) and commit pending changes
2. In Apple Developer portal, register each target iPhone's UDID
3. Regenerate the Ad Hoc provisioning profile with those UDIDs
4. Xcode → Product → Archive → Distribute App → Ad Hoc → export `.ipa`
5. Install via Apple Configurator 2 or Finder (drag-drop) on each device
6. On each device: open app once over cable so the Tap to Pay sheet
   prompts for Apple ID + terms acceptance
7. Smoke-test with a Stripe test card while `demoMode = true`
8. Flip `demoMode = false` and rebuild for production

---

## 7. Backend contract (already implemented, for reference)

| Method | Path | Notes |
|---|---|---|
| POST | `/auth/kiosk/token` | body `{kioskId, kioskSecret}` → JWT |
| POST | `/connection_token` | Stripe Terminal connection token (Bearer JWT) |
| POST | `/tap2pay/payments` | body `{campaignId, amount, currency}` → `{stripeId, clientSecret, ...}` |
| POST | `/tap2pay/payments/:stripeId/confirm` | Called **after** SDK confirm; finalizes capture and creates Donation row |

The `next-pending` polling endpoint exists but is **not used** — the bridge
push from the kiosk is the trigger.

---

## 8. Known quirks

- `2F.xcodeproj` is the original project; `Tap2FeedTerminal.xcodeproj` is the
  rename. Only the latter is maintained.
- `useSimulatedReader = true` in `Config.swift` is the safe default for
  iterating without taking real cards. Flip to `false` for real taps.
- Session timeout is 55s (`Config.sessionTimeoutSeconds`). If the user
  doesn't tap within that window, the bridge cancels and the kiosk resets.
- JWT refresh lead is 60s (`kioskTokenRefreshLeadSeconds`).
- App Icon was recently added (`AppIcon-1024.png`) — verify all required
  sizes are populated before archiving.

---

## 9. Secrets / credentials

> **Do not commit this file to a public remote.** `Secrets.swift` itself is
> gitignored; this doc is not. Keep `context.MD` out of any external repo
> push, or strip §9.1 before sharing further.

### 9.1 Values for `Tap2FeedTerminal/Secrets.swift`

```swift
import Foundation

enum Secrets {
    static let bridgeSecret = "52ab465b0230bf844009c8e2390e3bcb02e8de88e5add996463ada538a63aba6"
    static let kioskId      = "T2F-MIA-001"
    static let kioskSecret  = "O1-QdKIrm1QfNVq8z1f4cdmBSlw_uvBjtKVUuMQu8pE"
}
```

- `bridgeSecret` — shared secret with the Fly.io bridge (`tap2feed-bridge`).
  Same value lives in the bridge's Fly env. Rotate by updating both sides.
- `kioskId` / `kioskSecret` — kiosk record on the TYI backend. One record
  per device; ask the backend dev to provision more for additional iPhones.

### 9.2 Endpoints

- Backend: `https://v9.api.trackyourimpact.io`
- Bridge: `wss://tap2feed-bridge.fly.dev` (Fly.io, region `iad`, 1 machine)
- Bundle ID: `com.tap2feed.terminal`
- Stripe Location: UK (single, reused across kiosks)
- Default campaign ID: `66`
- Repo: private GitHub remote (current branch `main`, latest `f314747`)

---

## 10. Next-step checklist for the receiving dev

- [ ] Pull latest `main`, review uncommitted working-tree changes (§4.1)
- [ ] Decide and commit: restore entitlement, drop `2F.xcodeproj`, clean
      `.xcdistributionlogs` directories
- [ ] Get `Secrets.swift` values from Michael (out-of-band)
- [ ] Build to a registered iPhone, verify simulated tap end-to-end
- [ ] Run real-card test in Stripe test mode
- [ ] Confirm with Michael which devices need provisioning, collect UDIDs
- [ ] Cut Ad Hoc build, distribute to those devices
- [ ] (Longer-term) re-apply for App Store Tap to Pay entitlement scope to
      unblock TestFlight
