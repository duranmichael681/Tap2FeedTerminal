# Tap2Feed Terminal — Demo Readiness Checklist

Living doc. Updated as we make progress. Order roughly = critical path.

Legend: `[ ]` todo · `[~]` in progress · `[x]` done · `[!]` blocked

---

## Critical path (must work for demo)

- [x] Apple Tap to Pay entitlement approved
- [x] Stripe Tap to Pay access approved
- [x] iPhone registered as a Mobile Phone Reader on Stripe account
- [x] Backend already deployed (existing TYI NestJS API on Google Cloud Run; Stripe key already in Secret Manager). Tap2Feed is a new client of this shared backend.
- [x] **Bridge deployed to Fly.io** — `wss://tap2feed-bridge.fly.dev`, always-on (1 machine, `iad` region), shared-secret auth enabled. Secret lives in `Config.swift:6` (iPad) and `tap2feed/.env.local` (kiosk). Verified end-to-end on a real iPhone over public internet — both `role=ios` and `role=kiosk` connect through `wss://` and pass the secret check.
- [x] `POST /payments/stripe/connection-token` endpoint added to `init-tyi-api/src/common/payments/payments.controller.ts` (uncommitted — needs review/merge by backend dev)
- [~] **Backend dev (Sajid?) is implementing the API changes.** Message sent asking him to: (1) replace `STRIPE_SECRET_KEY=sk_test_placeholder` in `init-tyi-api/env/development.env:38` with real `rk_test_...`, (2) review/merge the `/connection-token` endpoint, (3) confirm restricted key scopes (Terminal Connection Tokens: Write, Terminal Readers/Locations: Read, PaymentIntents: Write, Customers + Ephemeral Keys: Write), (4) send back the deployed TYI backend base URL.
- [ ] **Receive deployed TYI backend base URL from dev** (replaces `http://localhost:3001`)
- [ ] Update `Tap2FeedTerminal/Config.swift:6` → `tyiBaseURL` to dev's URL
- [ ] Update `Tap2FeedTerminal/Config.swift:13` → `demoMode = false`
- [ ] Update `tap2feed/.env.local` → `REACT_APP_API_BASE` to dev's URL
- [ ] Restart kiosk (`npm start`) and rebuild iPad app after URL changes
- [ ] Test donor login credentials (email + password) received — or long-lived token
- [ ] `apptype` header value confirmed (mobile mode requires it per dev guide §2.3)
- [ ] Test `campaignId` + `supplierId` / `supplierCode` / `languageCode` defaults received from backend dev
- [ ] Working `curl` example confirming auth works against the dev backend
- [ ] `Config.swift` `loginEmail` / `loginToken` updated with real test creds
- [ ] Xcode: Signing & Capabilities → add **Tap to Pay on iPhone** capability
- [ ] Xcode: regenerate provisioning profile with the new entitlement
- [x] `TerminalManager.swift`: `useSimulatedReader` flag wired through `Config.swift` (default true; false only on demo device)
- [x] First successful build on a real iPhone XS+ (M2 milestone) — bridge connection confirmed live
- [ ] Accept Apple's Tap to Pay terms on the demo iPhone (one-time)
- [ ] First successful test-card tap end-to-end (M3 milestone — simulated reader OK; blocked on backend URL)
- [ ] First successful real-card tap end-to-end (M4 milestone — entitlement enabled)
- [ ] **SECURITY:** Move bridge secret out of `Config.swift` source (currently hardcoded). Keep `iosTerminal` repo private OR move secret to a gitignored xcconfig before committing.

## Demo polish (parallel — do whenever)

- [ ] Brand-check `BrandHeader.swift` (logo, colors, typography match Tap2Feed brand)
- [~] Idle screen looks great — CEO will see it 90% of the time (added breathing animation, clearer copy, "Secured by Stripe" footer; still needs brand logo + final color review)
- [x] Success haptic + chime on `SuccessView`
- [ ] Error states have clear retry / cancel buttons; no dead-end UI
- [ ] Network-drop recovery tested (turn off Wi-Fi mid-flow, confirm app recovers)
- [ ] Backend handles `/payments/next-pending` timeout cleanly (returns 204, app loops)

## Pre-demo logistics

- [ ] TestFlight build uploaded (safety net if Xcode/laptop fails day-of)
- [ ] TestFlight tester invitations sent (CEO + anyone present)
- [ ] Test-card cheat sheet printed (Stripe's Tap to Pay test cards)
- [ ] Refund script ready if doing live-mode test charges
- [ ] Stripe Dashboard bookmarked on laptop (can show charges appearing live)

## Day-of-demo checklist

- [ ] Demo iPhone: charged, Airplane mode OFF, Wi-Fi ON, **VPN OFF**, Location ON
- [ ] Demo iPhone: app foregrounded (Tap to Pay does not work in background)
- [ ] Backend pinged successfully within last 5 min
- [ ] Stripe Dashboard open in browser, Test mode toggle in correct state
- [ ] Kiosk reachable on same network as the iPhone

## Open questions

- [x] Where is the backend code? → `/Users/michaelduran/Desktop/Tap2Feed/init-tyi-api` (NestJS, owned by backend dev, deploys via cloudbuild to GCP)
- [ ] Where is the kiosk hosted for the demo? (still local `npm start` — decide before demo)
- [ ] Who is the Apple Team Agent for the entitlement? (still needed?)
- [ ] Demo location Wi-Fi: known-good, or unknown?
- [ ] Live-mode demo: charge real card and refund, or stay in test mode?

## Tomorrow's resume point

**You stopped here:** Bridge is fully live and tested on a real iPhone. Waiting on backend dev to deploy with the Stripe restricted key.

**First things to do tomorrow:**
1. Check if backend dev has replied with the deployed TYI base URL.
2. If yes → update `Config.swift:6`, `Config.swift:13` (`demoMode = false`), and `tap2feed/.env.local` `REACT_APP_API_BASE`. Restart kiosk, rebuild iPad app, run a $1 test-card payment with `useSimulatedReader = true`.
3. If no → ping him and in the meantime: (a) add Tap to Pay capability in Xcode Signing & Capabilities, (b) decide what to do about the bridge secret being hardcoded in `Config.swift` before any commit.
4. Verify the controller change in `init-tyi-api/src/common/payments/payments.controller.ts` is committed/PRed so dev sees it.
