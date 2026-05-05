# Tap2Feed Terminal — Demo Readiness Checklist

Living doc. Updated as we make progress. Order roughly = critical path.

Legend: `[ ]` todo · `[~]` in progress · `[x]` done · `[!]` blocked

---

## Critical path — tonight's CEO demo

### Done
- [x] Apple Tap to Pay entitlement approved
- [x] Stripe Tap to Pay access approved
- [x] iPhone registered as a Mobile Phone Reader on Stripe account
- [x] Backend deployed to live env: `https://v9.api.trackyourimpact.io`
- [x] Bridge deployed to Fly.io: `wss://tap2feed-bridge.fly.dev` (always-on, 1 machine, `iad`, shared-secret auth, end-to-end verified on real iPhone)
- [x] Bridge secret moved out of source — lives in `Tap2FeedTerminal/Secrets.swift` (gitignored). Template in `Secrets.swift.example`.
- [x] iOS repo committed + pushed to private GitHub remote
- [x] Tap to Pay capability added in Xcode Signing & Capabilities
- [x] Apple Tap to Pay terms accepted on demo iPhone
- [x] Stripe Dashboard bookmarked, Test mode confirmed
- [x] iPhone plugged into laptop, Xcode shows it as "ready for use"
- [x] `TerminalManager.swift`: `useSimulatedReader` flag wired through `Config.swift`
- [x] First successful build on real iPhone (M2) — bridge connection live

### Blocked on backend dev's reply
- [!] Receive `kioskId` + `kioskSecret` from dev (one record per device)
- [!] Receive answer on what `POST /tap2pay/payments` returns (clientSecret? stripeId? both?)
- [!] Receive answer on JWT TTL + refresh behavior
- [!] Receive answer on whether `next-pending` polling is required or if bridge-trigger is OK
- [!] Confirm `campaignId: 1` is valid on prod (or get a real test campaign ID)
- [!] Admin panel URL + login (if user creates kiosk records themselves)

### After dev replies (in order — ~45 min total)
- [ ] Add `kioskId` + `kioskSecret` to `Tap2FeedTerminal/Secrets.swift`
- [ ] Rewrite `TYIClient.swift`:
  - [ ] Replace `auth/login` flow with `POST /auth/kiosk/token` (kioskId + kioskSecret → JWT)
  - [ ] Change connection-token path to `POST /connection_token`
  - [ ] Replace `initSinglePayment()` with `POST /tap2pay/payments` (body: `{campaignId, amount, currency}`)
  - [ ] Add `POST /tap2pay/payments/:stripeId/confirm` after Stripe Terminal SDK succeeds
  - [ ] (Skip `next-pending` polling — keep bridge-trigger flow)
- [ ] Update `Config.swift:6` → `tyiBaseURL = https://v9.api.trackyourimpact.io`
- [ ] Update `Config.swift:13` → `demoMode = false`
- [ ] Update `tap2feed/.env.local` → `REACT_APP_API_BASE=https://v9.api.trackyourimpact.io`
- [ ] Restart kiosk (`npm start`)
- [ ] Rebuild iPad app, run end-to-end test with `useSimulatedReader = true`
- [ ] Verify $1 test charge appears in Stripe test dashboard (M3 milestone)
- [ ] Flip `useSimulatedReader = false`, tap real Stripe test card (M4 milestone)

---

## Day-of-demo checklist (run through 30 min before)

- [ ] Demo iPhone: charged, Airplane mode OFF, Wi-Fi ON, **VPN OFF**, Location ON
- [ ] Demo iPhone: app foregrounded (Tap to Pay does not work in background)
- [ ] Stripe Dashboard open, Test mode toggle ON
- [ ] Kiosk reachable (laptop running `npm start`, on same Wi-Fi as iPhone is fine but not required since bridge is hosted)
- [ ] Have a Stripe test card on hand (or use simulated reader if no physical card)
- [ ] One dry-run tap before showing CEO

---

## NOT needed for tonight (future work)

- TestFlight build / tester invites — running from Xcode with cabled iPhone is fine for same-room demo
- Kiosk deployed to a public host — `npm start` on laptop works
- Brand logo / final color polish on `BrandHeader.swift`
- Network-drop recovery testing
- Refund script — only relevant if charging real cards
- Live-mode (real-money) demo — staying in test mode
- Donor login flow / `apptype` / `firebase` headers — replaced by kiosk auth

---

## Resume notes

**Current state (2026-05-04 morning):** Everything that doesn't depend on the dev's reply is done. Single hard blocker is the kiosk credentials — without `kioskId` + `kioskSecret`, the iPad cannot authenticate with the live backend. No workaround.

**When dev replies:** follow the "After dev replies" section above. Total time from his message to a working demo is ~45 minutes.

**If dev doesn't reply in time:** demo cannot happen tonight. There is no fallback path that lets the iPad talk to the live backend without his credentials.
