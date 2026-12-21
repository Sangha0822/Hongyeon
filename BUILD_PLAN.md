# Hongyeon — Build Plan & Feature Spec (v3)

*A long-distance proximity app for two people. See how far apart you are and
which way to turn, without a battery-draining live map — plus a few small,
simple couple features.*

This is the single source of truth for what gets built and in what order. It's
a living document — update it whenever a step finishes or the plan changes.

**Status (December 2026):** Phases 0–6 complete (the Phase 6 design review moved
into v1.0). Release groundwork is done: account deletion with Apple token
revocation, push environments for Xcode and TestFlight builds, a public privacy
policy, the dev menu compiled out of release builds, backend tests with CI, and
deploys from CI. The first TestFlight build (1.0, build 1) runs on a real iPhone.
The "Always" permission is in, and every page has a chosen layout (`docs/design.md`).
Home is now our dates on a red thread, with the compass on its own tab.
v1.0 builds for iPhone only.
Every page is rebuilt in the new design (#142).
Pause sharing (#197), the nudge (#198) and shared plans (#199) are in.
**Next up: v1.0 step 9 — the iPhone home-screen widget (#200).**

---

## 1. The Locked Stack

| Layer | Choice | Why |
|---|---|---|
| Backend | **FastAPI (Python)**, self-built | Async fits an IO-bound event router; matches the backend skills you're building; it *is* the portfolio piece |
| Database | **PostgreSQL** + SQLAlchemy (async) + Alembic | Modern standard; migrations run automatically on deploy |
| Auth | **Sign in with Apple + Google** | Google alone fails App Store review (Guideline 4.8); Apple is the required privacy-equivalent option |
| Hosting | **Render** | Database on a paid plan; web service on the free plan until v1.0, then Starter (~$7/month) so it never sleeps |
| Deploys | **GitHub Actions** | Tests run on every PR; after they pass on `main`, CI tells Render to deploy that exact commit |
| Foreground realtime | **Polling now → WebSocket later** | Ship fast with polling; WebSocket is a post-launch upgrade |
| Background wake | **APNs silent push** | The only way iOS lets you wake a backgrounded app — not a choice, a constraint |
| Clients | SwiftUI for **iPhone** (v1.0 is iPhone-only), WidgetKit | watchOS and ActivityKit come after launch |

**Rough running cost:** about $7/month for an always-on web service once v1.0
ships, plus the database plan. APNs, Sign in with Apple, Google sign-in and
GitHub Pages are free. Photos (after launch) will add a storage cost.

---

## 2. What Hongyeon Does

### Built
- Sign in with Apple or Google; delete your account inside the app (Apple access revoked too).
- Onboarding: name, optional anniversary, sign-in, pairing with an invite code, location permission.
- Your phone reports its location when you meaningfully move; your partner's phone is woken with a silent push.
- Home shows the distance, a direction arrow and how long ago your partner's location was updated.
- "Day N together" counter from the couple's anniversary.
- Account sheet: disconnect, sign out, delete account, privacy policy.

### v1.0 — App Store launch (iPhone only)
- Background location that works for every user ("Always" permission asked properly).
- **Pause sharing** without disconnecting.
- **Nudge** — one tap sends your partner a "thinking of you" notification.
- **Next meetup countdown** — a shared "days until we meet" date.
- **iPhone home-screen widget** — distance and the red thread at a glance.
- A finished design pass, and an always-on server.

### After launch
- Shared diary.
- **Daily photo** — each of you posts one photo a day; both see today's pair.
- **Photo wall** — earlier daily photos, hanging along a red thread.
- **Apple Watch** — kept simple: see your partner's distance and direction, and nudge
  them with one tap from a complication or the watch app.
- "You're close" Live Activity and a live foreground compass.
- WebSockets, email sign-in, and the "Beyond" ideas in Section 5.

---

## 3. Architecture & Data Flow

Four principles:

1. **Movement trigger = significant-location-change, not geofence rings.**
   Core Location wakes each phone when its owner moves; the distance comes from
   the two coordinate pairs.

2. **The server stores only the latest location per user, overwriting each time.**
   No history. This is both the privacy promise and the whole storage model.

3. **Silent push is a best-effort freshener, not the backbone.**
   iOS throttles silent pushes. Design for "fresh within minutes," show
   timestamps, and never assume real-time delivery.

4. **Distance and direction are computed on-device.**
   The server only hands out the partner's latest coordinates. The phone computes
   distance (`CLLocation.distance(from:)`) and bearing (our own math), and rotates
   the arrow with the live compass heading.

### The loop, end to end
```
Partner A's phone moves
   → significant-location-change wakes the app in the background
   → app POSTs {lat, lng} to FastAPI
   → server overwrites A's row in location_states
   → server fires a silent push to B (to B's sandbox or production APNs server)
   → B's phone wakes, GETs A's latest location
   → B's Home (and later widget / watch) shows "N mi away · updated now"
```

---

## 4. Database Schema

| Table | Columns | Purpose |
|---|---|---|
| `users` | `id`, `auth_provider`, `provider_subject`, `email`, `partner_id`, `display_name`, `anniversary`, `apns_token`, `apns_environment`, `apple_refresh_token`, `sharing_paused_at`, `last_nudge_at`, `unseen_hearts` | Account, couple link, push routing, the Apple token revoked on deletion, when sharing was paused, and the nudge's gap and waiting hearts |
| `pairing_codes` | `code`, `creator_id`, `expires_at` | Invite codes, valid 24 hours |
| `location_states` | `user_id` (PK), `lat`, `lng`, `updated_at` | **Overwrites itself.** Only the current location — no history |
| `couples` | `id`, `user_a_id`, `user_b_id` (unique pair, lower id first), `anniversary`, `created_at`, `ended_at` | The two of us while paired, and 30 days after a disconnect so the same pair can get it back; a daily cleanup deletes it after that |
| `plans` | `id`, `couple_id` (cascade), `created_by`, `title`, `kind`, `start_date`, `end_date`, `place`, `note`, `is_tentative`, `tentative_by`, `created_at` | Our plans, on days (no times) |

`users.anniversary` holds only my own answer before pairing; pairing moves it onto the couple.

Planned additions (exact columns decided when each step starts): diary entries, daily photos
and image storage outside PostgreSQL (after launch).

---

## 5. Roadmap

### How every feature is built
1. A GitHub issue (Goal / Scope / Definition of done / Context).
2. Backend PR with tests, when the feature needs the server. CI deploys it after merge.
3. App PR. Claude verifies the logic; I test design, feel and real-device behavior.
4. **Privacy check** — if the feature stores a new kind of data, update the privacy
   policy, the App Privacy answers in App Store Connect, and tell users in the app
   before it takes effect (the policy promises this).
5. A new TestFlight build when it's worth living with.

### Done

- **Phase 0 — De-risk the loop** ✅ Location → backend → silent push → partner fetch, measured on real devices.
- **Phase 1 — Backend + pairing** ✅ FastAPI, PostgreSQL, Apple + Google sign-in, invite codes, deployed to Render.
- **Phase 2 — iOS location engine** ✅ Significant-location-change reporting and the POST path.
- **Phase 3 — APNs silent push** ✅ Partner wake-ups, best-effort.
- **Phase 4 — UI & navigation** ✅ Real screens replaced the debug buttons.
- **Phase 5 — Distance & direction on iPhone** ✅ Distance, on-device bearing and an animated arrow.
- **Phase 6 — Onboarding** ✅ Welcome → name → anniversary → sign-in → partner choice → invite / enter
  code → "You're connected!" → location permission → Home with "Day N". Returning users are routed
  to whatever step they're missing. Diagram: `docs/images/onboarding-flow.svg`.
- **Release groundwork** ✅ Backend tests + CI (#148, #149), deploys from CI (#151, #190), account
  deletion and Apple revocation (#177), push environments (#178), privacy policy and App Privacy
  (#179), dev menu out of release builds (#117), first TestFlight build.

### v1.0 — App Store launch (in this order)

1. ✅ **"Always" location permission (#116).** A contextual step after "While Using" explains
   why, then asks for "Always", with a reminder on Home if it's declined.
2. ✅ **Design direction (#195).** Every page has a layout chosen from real apps on Mobbin; the
   colours and fonts stay. Written down in `docs/design.md`.
3. ✅ **New Home, tab bar and Compass tab (#203).** Home becomes the couple's dates on a red thread; the
   distance and compass move to their own tab (`docs/design.md`, After pairing). Built first so
   pause, the nudge and the countdown land straight on it.
4. ✅ **iPhone only (#196).** Drop iPad as a target, so the App Store doesn't need iPad screenshots or an
   iPad layout review.
5. ✅ **Design pass (#142).** Rebuilt the onboarding, pairing and location pages, the Account and
   Anniversary sheets and the launch screen from `docs/design.md` (#206, #207, #208). The
   one-time "Welcome home" screen was dropped: Connected and Home's thread already give that
   moment.
6. ✅ **Pause sharing (#197).** Stop sending your location without disconnecting; your partner sees
   "paused" instead of a stale distance. Pausing deletes the stored location (#210); the
   switch is on Compass and in the Account sheet.
7. ✅ **Nudge — "thinking of you" (#198).** Tap the heart on Home as often as you like; the combo
   goes out as one visible notification with a random line (#212, #214). Hearts sent while your
   partner is away add up into one heart jar when they open the app.
8. ✅ **Plans together (#199).** Grew from one meetup date into shared plans: meetups, video
   dates, special days and more, with days, a place, a note and "not sure yet" that the other
   one confirms. A Plans tab with a ticket for the next meetup; the next three plans hang on
   Home's thread. Plans and the anniversary belong to the couple and come back if the same two
   reconnect within 30 days (#216, #217).
9. **iPhone home-screen widget.** Distance, updated-ago and a red-thread visual. Needs an App
   Group so the app and widget share data. Option to decide then: a nudge button on the widget.
10. **iOS unit tests (#150)** for the app's logic (day count, distance format, bearing, account
   status), alongside the steps above where they touch that logic.
11. **Launch prep.**
   - Render Starter, and rotate the database password.
   - `ITSAppUsesNonExemptEncryption = NO`, and bump the build number for each upload.
   - App Store listing: iPhone screenshots, description, support URL, US-only availability,
     age rating.
   - **App Review access:** pairing is required, so a reviewer signing in alone gets stuck on
     "Connect with your partner." Prepare a waiting demo partner and an invite code (or another
     route) and explain it, plus "Always" location, in the review notes.
   - A last TestFlight round with my partner, then submit.

### After launch

- **Phase 8 — Shared diary.** Notes both partners can write; new data model and CRUD endpoints.
- **Phase 9 — Daily photo + photo wall.** One photo a day from each partner, shown as today's
  pair, with earlier days hanging along a red thread. First feature that stores files: upload,
  storage outside PostgreSQL, a new cost, and a privacy update. Profile photos can use the same
  storage.
- **Phase 10 — Apple Watch.** Simple on purpose: partner distance and direction, and a one-tap
  nudge from a complication or the watch app. Shares the session with the iPhone (#72).
- **Phase 11 — Live Activity + live compass.** "You're close" in the Smart Stack; a foreground
  compass polling every few seconds.
- **Phase 12 — Polish.** WebSockets, iPad if it's ever wanted, extra features.

### Beyond — Hongyeon as a couple app, not just a location app
Location is the anchor; later ideas include a couple nickname (#126), streaks, or a
shared calendar. Revisit only once v1.0 is live and stable.

### Backlog — ideas not yet assigned
- QR code scan-to-pair (#106)
- Metric vs. imperial distance setting (#123)
- Couple nickname / shared team name (#126)
- Custom red-thread illustration instead of the arrow (#128)
- Email sign-in with a one-time code — needs an email service, a custom domain and rate limits.
  Open question: same email via Apple and via email — one account or two?
- Editing your name after onboarding (the anniversary became editable in the Account sheet, #142)
- More than one device per account (today, one push token per account)

---

## 6. Risks to Watch

- **"Always" location in App Review** — Apple checks that the app clearly explains why it needs
  background location and that the feature really uses it. Ask in context, never bundled into
  the first launch.
- **App Review can't pair alone** — see v1.0 step 11. First submissions are often rejected once;
  plan for a revision cycle.
- **Silent push timing** — throttled by iOS; never the backbone of "live."
- **Notification spam** — handled: a combo of taps is one push, and the server keeps 2 seconds between pushes (#198).
- **New data, new promises** — every new data type needs the privacy update in Section 5.
- **Free server sleeps** — the first request after 15 quiet minutes waits 30–60s until Render
  Starter (v1.0 step 11).
- **Photo storage (Phase 9)** — a new service, a new cost and a new privacy disclosure.
- **F-1 visa** — keep the app free with no ads, tips or purchases; ask the school's DSO before
  ever earning money from it.

---

## 7. Auth Compliance Note (Guideline 4.8)

Any app offering a third-party login must also offer an equivalent service that limits data to
name + email, allows a private email, and doesn't track for ads. Google Sign-In doesn't meet that
bar; Sign in with Apple does. Offering both is the clean path to approval. After a user signs in
with Apple, don't re-ask for their name or email — Hongyeon asks for the name *before* sign-in and
requests only the email scope from Apple.
